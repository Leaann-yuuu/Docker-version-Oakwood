"""
Unified, lightweight OCR Engine for Oakwood LPR Gate Controller.

Supports:
  - `rapidocr` (default): ONNX Runtime PaddleOCR (DBNet + SVTR/CRNN).
    ~4-6x faster on CPU (Ryzen 5 5600G) and uses ~1 GB less RAM than PyTorch/EasyOCR.
  - `easyocr` (fallback): Legacy PyTorch EasyOCR when OCR_ENGINE=easyocr or RapidOCR is unavailable.
  - Optional ONNX YOLO plate detector: Drop a license-plate YOLOv8 ONNX model at
    `src/python/models/plate_detector.onnx` (or set `PLATE_DETECTOR_MODEL`) to auto-crop
    the plate region in memory before OCR while keeping the full frame for live streaming & logs.
"""

from __future__ import annotations

import os
import threading
import time
from typing import Any

import cv2
import numpy as np

from .plate_utils import filter_allowlist

_ENGINE_LOCK = threading.Lock()
_SHARED_ENGINE: "OcrEngine | None" = None


class _OnnxPlateDetector:
    """Optional YOLOv8 ONNX license-plate pre-detector (active only when model file exists)."""

    def __init__(self, model_path: str, conf_threshold: float = 0.35, input_size: int = 640):
        import onnxruntime as ort

        self.model_path = model_path
        self.conf_threshold = conf_threshold
        self.input_size = input_size
        self.session = ort.InferenceSession(model_path, providers=["CPUExecutionProvider"])
        self.input_name = self.session.get_inputs()[0].name

    def detect_boxes(self, image: np.ndarray) -> list[tuple[int, int, int, int, float]]:
        """Return list of (x1, y1, x2, y2, score) plate bounding boxes in original image coordinates."""
        if image is None or image.size == 0:
            return []
        if image.ndim == 2:
            bgr = cv2.cvtColor(image, cv2.COLOR_GRAY2BGR)
        else:
            bgr = image

        orig_h, orig_w = bgr.shape[:2]
        resized = cv2.resize(bgr, (self.input_size, self.input_size), interpolation=cv2.INTER_LINEAR)
        rgb = cv2.cvtColor(resized, cv2.COLOR_BGR2RGB).astype(np.float32) / 255.0
        blob = np.transpose(rgb, (2, 0, 1))[None, ...]

        outputs = self.session.run(None, {self.input_name: blob})
        preds = np.squeeze(outputs[0])
        if preds.ndim == 2 and preds.shape[0] < preds.shape[1]:
            preds = preds.T  # (N, 5+)

        boxes: list[tuple[int, int, int, int, float]] = []
        sx = orig_w / float(self.input_size)
        sy = orig_h / float(self.input_size)

        for row in preds:
            if len(row) < 5:
                continue
            cx, cy, bw, bh = row[:4]
            score = float(np.max(row[4:]))
            if score < self.conf_threshold:
                continue
            x1 = max(0, int((cx - bw / 2.0) * sx))
            y1 = max(0, int((cy - bh / 2.0) * sy))
            x2 = min(orig_w, int((cx + bw / 2.0) * sx))
            y2 = min(orig_h, int((cy + bh / 2.0) * sy))
            if (x2 - x1) >= 16 and (y2 - y1) >= 8:
                boxes.append((x1, y1, x2, y2, score))

        boxes.sort(key=lambda b: b[4], reverse=True)
        return boxes[:3]


class OcrEngine:
    """
    Drop-in replacement for `easyocr.Reader` exposing `.readtext(...)`
    with identical `(bbox_4pts, text, confidence)` output format.
    """

    def __init__(self, preferred_engine: str | None = None):
        env_pref = (preferred_engine or os.environ.get("OCR_ENGINE") or "rapidocr").strip().lower()
        self.engine_name = "none"
        self.uses_gpu = False
        self._rapid_ocr: Any = None
        self._easy_reader: Any = None
        self._plate_detector: _OnnxPlateDetector | None = None
        self._infer_lock = threading.Lock()
        self.last_inference_ms: float = 0.0

        self._init_plate_detector()

        if env_pref in ("rapidocr", "onnx", "auto"):
            if self._try_init_rapidocr():
                return
            print("[OcrEngine] RapidOCR unavailable; falling back to EasyOCR...")
            self._try_init_easyocr()
        elif env_pref == "easyocr":
            if not self._try_init_easyocr():
                print("[OcrEngine] EasyOCR unavailable; falling back to RapidOCR...")
                self._try_init_rapidocr()
        else:
            if not self._try_init_rapidocr():
                self._try_init_easyocr()

    def _init_plate_detector(self) -> None:
        default_path = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "models", "plate_detector.onnx")
        model_path = os.environ.get("PLATE_DETECTOR_MODEL") or default_path
        if model_path and os.path.isfile(model_path):
            try:
                self._plate_detector = _OnnxPlateDetector(model_path)
                print(f"[OcrEngine] Loaded ONNX plate detector: {model_path}")
            except Exception as exc:
                print(f"[OcrEngine] Could not load optional plate detector ({exc}); using direct ROI OCR.")
                self._plate_detector = None

    def _try_init_rapidocr(self) -> bool:
        try:
            from rapidocr_onnxruntime import RapidOCR

            cpu_threads = max(1, min(6, os.cpu_count() or 4))
            self._rapid_ocr = RapidOCR(
                intra_op_num_threads=cpu_threads,
                inter_op_num_threads=1,
            )
            self.engine_name = "rapidocr-onnx"
            self.uses_gpu = False
            print(f"[OcrEngine] RapidOCR ONNX loaded (CPU threads={cpu_threads}, PyTorch NOT loaded).")
            return True
        except Exception as exc:
            print(f"[OcrEngine] RapidOCR init failed: {exc}")
            return False

    def _try_init_easyocr(self) -> bool:
        try:
            import easyocr
            import torch

            gpu_ok = bool(torch.cuda.is_available())
            if not gpu_ok:
                torch.set_num_threads(os.cpu_count() or 6)
            self._easy_reader = easyocr.Reader(["en"], gpu=gpu_ok)
            self.engine_name = f"easyocr-{'gpu' if gpu_ok else 'cpu'}"
            self.uses_gpu = gpu_ok
            print(f"[OcrEngine] EasyOCR loaded ({'GPU' if gpu_ok else 'CPU'}).")
            return True
        except Exception as exc:
            print(f"[OcrEngine] EasyOCR init failed: {exc}")
            return False

    @property
    def available(self) -> bool:
        return self._rapid_ocr is not None or self._easy_reader is not None

    def readtext(
        self,
        image: np.ndarray,
        allowlist: str | None = None,
        canvas_size: int = 576,
        mag_ratio: float = 1.0,
    ) -> list[tuple[list[list[float]], str, float]]:
        """
        Run OCR and return EasyOCR-compatible tuples: [(bbox_4pts, text, confidence), ...].
        Does NOT mutate or crop the caller's original frame.
        """
        if image is None or image.size == 0 or not self.available:
            return []

        t0 = time.perf_counter()
        try:
            # Optional plate pre-detector: crop temporary plate boxes in memory only
            if self._plate_detector is not None and image.shape[1] >= 240:
                plate_boxes = self._plate_detector.detect_boxes(image)
                if plate_boxes:
                    merged: list[tuple[list[list[float]], str, float]] = []
                    for (x1, y1, x2, y2, _score) in plate_boxes:
                        crop = image[y1:y2, x1:x2]
                        if crop.size == 0:
                            continue
                        sub_results = self._run_backend(crop, allowlist, canvas_size, mag_ratio)
                        for (bbox, text, conf) in sub_results:
                            shifted = [[pt[0] + x1, pt[1] + y1] for pt in bbox]
                            merged.append((shifted, text, conf))
                    if merged:
                        return merged

            return self._run_backend(image, allowlist, canvas_size, mag_ratio)
        finally:
            self.last_inference_ms = (time.perf_counter() - t0) * 1000.0

    def _run_backend(
        self,
        image: np.ndarray,
        allowlist: str | None,
        canvas_size: int,
        mag_ratio: float,
    ) -> list[tuple[list[list[float]], str, float]]:
        if self._rapid_ocr is not None:
            bgr = cv2.cvtColor(image, cv2.COLOR_GRAY2BGR) if image.ndim == 2 else image
            with self._infer_lock:
                raw_results, _ = self._rapid_ocr(bgr, use_det=True, use_cls=False, use_rec=True)
            if not raw_results:
                return []
            formatted: list[tuple[list[list[float]], str, float]] = []
            for item in raw_results:
                if not item or len(item) < 3:
                    continue
                bbox, text, score = item[0], str(item[1]), float(item[2])
                filtered = filter_allowlist(text, allowlist) if allowlist else text
                if not filtered:
                    continue
                pts = [[float(p[0]), float(p[1])] for p in bbox]
                formatted.append((pts, filtered, score))
            return formatted

        if self._easy_reader is not None:
            with self._infer_lock:
                return self._easy_reader.readtext(
                    image,
                    allowlist=allowlist,
                    canvas_size=canvas_size,
                    mag_ratio=mag_ratio,
                )

        return []


def get_shared_ocr_engine(preferred_engine: str | None = None) -> OcrEngine:
    """Return a shared thread-safe OcrEngine singleton (prevents loading 2 models for Entrance + Exit)."""
    global _SHARED_ENGINE
    with _ENGINE_LOCK:
        if _SHARED_ENGINE is None:
            _SHARED_ENGINE = OcrEngine(preferred_engine=preferred_engine)
        return _SHARED_ENGINE

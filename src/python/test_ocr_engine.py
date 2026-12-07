"""Unit tests & live speed benchmark for the modular RapidOCR ONNX engine."""

import os
import sys
import time
import unittest

import cv2
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from lpr.ocr_engine import OcrEngine
from lpr.plate_utils import clean_plate_text, filter_allowlist, generate_plate_variants
import lpr_gate_controller as ctrl


def _make_plate_image(plate_text: str) -> np.ndarray:
    """Create a realistic 720p driveway-like frame containing a white PH license plate."""
    frame = np.full((720, 1280, 3), 65, dtype=np.uint8)
    # Draw white plate rectangle near lower-center (inside the 25%-95% ROI)
    cv2.rectangle(frame, (440, 360), (840, 470), (245, 245, 245), -1)
    cv2.rectangle(frame, (440, 360), (840, 470), (30, 30, 30), 4)
    cv2.putText(
        frame,
        plate_text,
        (468, 438),
        cv2.FONT_HERSHEY_SIMPLEX,
        2.1,
        (15, 15, 15),
        5,
        cv2.LINE_AA,
    )
    return frame


class TestModularOcrEngine(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        t0 = time.perf_counter()
        cls.engine = OcrEngine("rapidocr")
        cls.load_ms = (time.perf_counter() - t0) * 1000.0
        print(f"\n[Benchmark] Loaded '{cls.engine.engine_name}' in {cls.load_ms:.0f} ms")

    def test_plate_utils_normalization_and_variants(self):
        self.assertEqual(clean_plate_text("abc-1234 "), "ABC1234")
        self.assertIn("ABC1234", generate_plate_variants("ABCI234"))
        self.assertEqual(filter_allowlist("abc-1234!@#", "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 "), "ABC1234")

    def test_rapidocr_reads_ph_car_plate_and_preserves_full_frame(self):
        self.assertTrue(self.engine.available)
        self.assertEqual(self.engine.engine_name, "rapidocr-onnx")

        frame = _make_plate_image("ABC 1234")
        orig_shape = frame.shape

        roi = frame[int(720 * 0.25):int(720 * 0.95), :]
        scaled = cv2.resize(roi, (576, int(roi.shape[0] * 576 / 1280)), interpolation=cv2.INTER_AREA)

        # Warmup + timed run
        self.engine.readtext(scaled, allowlist="ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789- ")
        results = self.engine.readtext(scaled, allowlist="ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789- ")
        merged = ctrl.merge_adjacent_ocr_boxes(results)

        texts = [clean_plate_text(t) for (_box, t, _conf) in merged]
        print(f"[Benchmark] Synthetic PH car plate -> detected={texts} in {self.engine.last_inference_ms:.1f} ms")

        self.assertEqual(frame.shape, orig_shape, "Original full-car frame must remain uncropped")
        self.assertTrue(any("ABC1234" in t for t in texts), f"Expected ABC1234 in {texts}")

    def test_rapidocr_reads_ph_motorcycle_plate(self):
        frame = _make_plate_image("646 5SR")
        roi = frame[int(720 * 0.25):int(720 * 0.95), :]
        scaled = cv2.resize(roi, (576, int(roi.shape[0] * 576 / 1280)), interpolation=cv2.INTER_AREA)

        results = self.engine.readtext(scaled, allowlist="ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789- ")
        merged = ctrl.merge_adjacent_ocr_boxes(results)
        texts = [clean_plate_text(t) for (_box, t, _conf) in merged]
        print(f"[Benchmark] Synthetic PH moto plate -> detected={texts} in {self.engine.last_inference_ms:.1f} ms")
        self.assertTrue(any("6465SR" in t for t in texts), f"Expected 6465SR in {texts}")


if __name__ == "__main__":
    unittest.main(verbosity=2)

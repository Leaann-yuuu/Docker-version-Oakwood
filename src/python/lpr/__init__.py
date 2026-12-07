"""Modular License Plate Recognition (LPR) package for Oakwood Gate Controller."""

from .ocr_engine import OcrEngine, get_shared_ocr_engine
from .plate_utils import clean_plate_text, generate_plate_variants

__all__ = [
    "OcrEngine",
    "get_shared_ocr_engine",
    "clean_plate_text",
    "generate_plate_variants",
]

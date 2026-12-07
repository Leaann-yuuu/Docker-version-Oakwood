"""Pure Philippine license plate normalization & OCR variant helpers."""

import re

_DIGIT_TO_LETTER = {"0": "O", "1": "I", "2": "Z", "5": "S", "6": "G", "8": "B"}
_LETTER_TO_DIGIT = {"O": "0", "Q": "0", "D": "0", "I": "1", "L": "1", "Z": "2", "S": "5", "G": "6", "B": "8"}


def clean_plate_text(raw_text: str) -> str:
    """Strip non-alphanumeric chars and normalize to uppercase."""
    if not raw_text:
        return ""
    return re.sub(r"[^A-Z0-9]", "", str(raw_text).upper())


def generate_plate_variants(cleaned: str) -> list[str]:
    """
    Produce likely Philippine plate normalizations (e.g. LLLDDDD, LLLDDD, DDDLLL)
    to correct common OCR ambiguities like O/0, I/1, B/8, S/5.
    """
    cleaned = clean_plate_text(cleaned)
    if len(cleaned) < 4 or len(cleaned) > 8:
        return []

    variants: list[str] = [cleaned]

    # Standard 6- or 7-char PH private car plate: 3 letters + 3-4 digits (e.g. ABC1234)
    if len(cleaned) in (6, 7):
        prefix = "".join(_DIGIT_TO_LETTER.get(ch, ch) for ch in cleaned[:3])
        suffix = "".join(_LETTER_TO_DIGIT.get(ch, ch) for ch in cleaned[3:])
        if prefix.isalpha() and suffix.isdigit():
            cand = prefix + suffix
            if cand not in variants:
                variants.append(cand)

        # Philippine motorcycle plate: 3 digits + 3 letters (e.g. 6465SR / 123ABC)
        num_prefix = "".join(_LETTER_TO_DIGIT.get(ch, ch) for ch in cleaned[:3])
        let_suffix = "".join(_DIGIT_TO_LETTER.get(ch, ch) for ch in cleaned[3:])
        if num_prefix.isdigit() and let_suffix.isalpha():
            cand = num_prefix + let_suffix
            if cand not in variants:
                variants.append(cand)

    return variants


def filter_allowlist(text: str, allowlist: str | None) -> str:
    """Filter OCR text to characters permitted by allowlist."""
    if not text or not allowlist:
        return text or ""
    allowed = set(allowlist.upper())
    return "".join(ch for ch in text.upper() if ch in allowed).strip()

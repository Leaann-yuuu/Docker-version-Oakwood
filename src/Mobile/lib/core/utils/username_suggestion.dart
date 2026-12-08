import 'package:flutter/services.dart';

/// Pure client-side username suggestion helper mirroring App\Services\UsernameService.
/// Produces deterministic, human-friendly usernames like "juan.santos" with zero randomness.
class UsernameSuggestion {
  UsernameSuggestion._();

  static final RegExp _validUsernameRegex =
      RegExp(r'^[a-z0-9]+([._-][a-z0-9]+)*$');

  static String sanitizeSegment(String value) {
    final lower = value.toLowerCase();
    // Fold common Latin diacritics without extra dependencies
    const replacements = {
      'á': 'a', 'à': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a',
      'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
      'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
      'ó': 'o', 'ò': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o',
      'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
      'ñ': 'n', 'ç': 'c',
    };
    final buffer = StringBuffer();
    for (final rune in lower.runes) {
      final ch = String.fromCharCode(rune);
      buffer.write(replacements[ch] ?? ch);
    }
    return buffer.toString().replaceAll(RegExp(r'[^a-z0-9]'), '');
  }

  static String suggest(String firstName, String lastName) {
    final first = sanitizeSegment(firstName);
    final last = sanitizeSegment(lastName);
    final f = first.length > 20 ? first.substring(0, 20) : first;
    final l = last.length > 20 ? last.substring(0, 20) : last;

    if (f.isNotEmpty && l.isNotEmpty) {
      return '$f.$l';
    }
    return f.isNotEmpty ? f : l;
  }

  static String? validateOptional(String? value) {
    final trimmed = (value ?? '').trim().toLowerCase();
    if (trimmed.isEmpty) return null;
    if (trimmed.length < 3) {
      return 'Username must be at least 3 characters';
    }
    if (trimmed.length > 50) {
      return 'Username must be at most 50 characters';
    }
    if (!_validUsernameRegex.hasMatch(trimmed)) {
      return 'Use lowercase letters, numbers, dots, underscores, or hyphens only';
    }
    return null;
  }
}

/// Restricts Preferred Username input to lowercase alphanumeric and `.`, `_`, `-`.
class UsernameInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final cleaned = newValue.text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9._-]'), '');
    return TextEditingValue(
      text: cleaned,
      selection: TextSelection.collapsed(
        offset: cleaned.length.clamp(0, cleaned.length),
      ),
    );
  }
}

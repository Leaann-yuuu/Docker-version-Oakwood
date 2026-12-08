import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_colors.dart';
import '../core/storage/secure_storage.dart';

class PaletteNotifier extends Notifier<AppPalette> {
  final SecureStorage _storage = SecureStorage();

  @override
  AppPalette build() {
    _loadPersistedTheme();
    return AppColors.currentPalette;
  }

  Future<void> _loadPersistedTheme() async {
    try {
      final savedMode = await _storage.getThemeMode();
      if (savedMode != null && savedMode.isNotEmpty) {
        final palette = AppPalette.fromString(savedMode);
        AppColors.currentPalette = palette;
        state = palette;
        return;
      }
      // Graceful migration from legacy multi-palette key
      final savedPalette = await _storage.getPalette();
      if (savedPalette != null && savedPalette.isNotEmpty) {
        final palette = AppPalette.fromString(savedPalette);
        AppColors.currentPalette = palette;
        state = palette;
        await _storage.saveThemeMode(palette.key);
        return;
      }
      // First-launch default: Oakwood Emerald Light
      AppColors.currentPalette = AppPalette.emeraldLight;
      state = AppPalette.emeraldLight;
    } catch (_) {}
  }

  Future<void> setPalette(AppPalette palette) async {
    AppColors.currentPalette = palette;
    state = palette;
    try {
      await _storage.savePalette(palette.key);
      await _storage.saveThemeMode(palette.key);
    } catch (_) {}
  }

  Future<AppPalette> toggleMode() async {
    final next = state.next;
    await setPalette(next);
    return next;
  }

  Future<AppPalette> cyclePalette() => toggleMode();
}

final paletteProvider =
    NotifierProvider<PaletteNotifier, AppPalette>(PaletteNotifier.new);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    final palette = ref.watch(paletteProvider);
    return palette.isDark ? ThemeMode.dark : ThemeMode.light;
  }

  Future<void> toggleTheme() async {
    await ref.read(paletteProvider.notifier).toggleMode();
  }

  Future<void> setTheme(ThemeMode mode) async {
    final target = mode == ThemeMode.dark
        ? AppPalette.emeraldDark
        : AppPalette.emeraldLight;
    await ref.read(paletteProvider.notifier).setPalette(target);
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

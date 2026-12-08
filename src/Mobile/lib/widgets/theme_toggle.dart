import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/constants/app_colors.dart';
import '../core/utils/toast_helper.dart';
import '../providers/theme_provider.dart';

enum ThemeToggleVariant {
  /// Compact circular Light/Dark button for headers & app bars
  compact,

  /// Pill button with Sun/Moon icon and active mode label
  pill,

  /// Full-width settings row with title, icon, and Emerald switch pill
  expanded,
}

/// Unified Oakwood Emerald Light / Dark toggle (matching Web ThemeToggle).
class ThemeToggle extends ConsumerWidget {
  final ThemeToggleVariant variant;
  final VoidCallback? onToggled;

  const ThemeToggle({
    super.key,
    this.variant = ThemeToggleVariant.compact,
    this.onToggled,
  });

  Future<void> _handleToggle(BuildContext context, WidgetRef ref) async {
    HapticFeedback.lightImpact();
    final next = await ref.read(paletteProvider.notifier).toggleMode();
    onToggled?.call();
    if (context.mounted) {
      ToastHelper.showInfo(context, 'Switched to ${next.displayName}');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activePalette = ref.watch(paletteProvider);
    final p = AppPaletteColors.of(activePalette);

    switch (variant) {
      case ThemeToggleVariant.compact:
        return _buildCompact(context, ref, p);
      case ThemeToggleVariant.pill:
        return _buildPill(context, ref, p);
      case ThemeToggleVariant.expanded:
        return _buildExpanded(context, ref, p);
    }
  }

  /// Compact frosted circular Light/Dark button for hero headers & app bars
  Widget _buildCompact(
    BuildContext context,
    WidgetRef ref,
    AppPaletteColors p,
  ) {
    final isDark = p.isDark;
    return Tooltip(
      message: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _handleToggle(context, ref),
          borderRadius: BorderRadius.circular(18.r),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 34.r,
            height: 34.r,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.20),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.35),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  isDark
                      ? Icons.dark_mode_rounded
                      : Icons.light_mode_rounded,
                  size: 17.r,
                  color: Colors.white,
                ),
                Positioned(
                  right: 5.r,
                  bottom: 5.r,
                  child: Container(
                    width: 6.r,
                    height: 6.r,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF34D399)
                          : const Color(0xFFA7F3D0),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Pill toggle button with Sun/Moon icon and mode name
  Widget _buildPill(
    BuildContext context,
    WidgetRef ref,
    AppPaletteColors p,
  ) {
    final isDark = p.isDark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _handleToggle(context, ref),
        borderRadius: BorderRadius.circular(24.r),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
          decoration: BoxDecoration(
            color: p.bgCard,
            borderRadius: BorderRadius.circular(24.r),
            border: Border.all(color: p.borderSubtle, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.06),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                size: 15.r,
                color: p.accent,
              ),
              SizedBox(width: 6.w),
              Text(
                p.palette.displayName,
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w700,
                  color: p.textMain,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Full-width settings row with Emerald Light/Dark switch
  Widget _buildExpanded(
    BuildContext context,
    WidgetRef ref,
    AppPaletteColors p,
  ) {
    final isDark = p.isDark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _handleToggle(context, ref),
        borderRadius: BorderRadius.circular(14.r),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 13.h),
          decoration: BoxDecoration(
            color: p.bgCard,
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(color: p.borderSubtle),
          ),
          child: Row(
            children: [
              Container(
                width: 38.r,
                height: 38.r,
                decoration: BoxDecoration(
                  color: p.accentSoft,
                  borderRadius: BorderRadius.circular(11.r),
                ),
                child: Icon(
                  isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                  size: 19.r,
                  color: p.accentText,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Appearance',
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w700,
                        color: p.textMain,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      p.palette.displayName,
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w500,
                        color: p.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              // Emerald switch pill matching Web ThemeToggle
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 48.w,
                height: 26.h,
                padding: EdgeInsets.all(3.r),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF10B981)
                      : const Color(0xFF059669),
                  borderRadius: BorderRadius.circular(999.r),
                ),
                child: AnimatedAlign(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  alignment:
                      isDark ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    width: 20.r,
                    height: 20.r,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF050806) : Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isDark
                          ? Icons.dark_mode_rounded
                          : Icons.light_mode_rounded,
                      size: 12.r,
                      color: isDark
                          ? const Color(0xFF34D399)
                          : const Color(0xFF047857),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

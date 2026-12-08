import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  static const Color _oakEmerald = Color(0xFF059669);
  static const Color _oakForest = Color(0xFF065F46);

  late AnimationController _logoController;
  late AnimationController _pulseController;
  late Animation<double> _fadeAnim;
  late Animation<double> _scaleAnim;

  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();

    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    _fadeAnim = CurvedAnimation(parent: _logoController, curve: Curves.easeOut);
    _scaleAnim = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(
        parent: _logoController,
        curve: Curves.easeOutBack,
      ),
    );

    _logoController.forward();

    // Check auth status after minimum splash display
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (!mounted || _hasNavigated) return;
      final authState = ref.read(authProvider);
      if (!authState.isLoading) {
        _navigate(authState.value != null);
      }
    });

    // Safety fallback timeout after 3 seconds
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && !_hasNavigated) {
        final authState = ref.read(authProvider);
        _navigate(authState.value != null);
      }
    });
  }

  @override
  void dispose() {
    _logoController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _navigate(bool isAuthenticated) {
    if (!mounted || _hasNavigated) return;
    _hasNavigated = true;
    Navigator.of(context).pushReplacementNamed(
      isAuthenticated ? AppRouter.main : AppRouter.login,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authProvider, (_, next) {
      if (!next.isLoading) {
        _navigate(next.value != null);
      }
    });

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: const Color(0xFFECFDF5),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Stack(
          children: [
            // Clean light-mode Oakwood Emerald gradient background
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xFFFFFFFF),
                    Color(0xFFF8FBF9),
                    Color(0xFFECFDF5),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),

            // Soft decorative pulsing rings in Oakwood Emerald
            Center(
              child: AnimatedBuilder(
                animation: _pulseController,
                builder: (_, _) {
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      Opacity(
                        opacity:
                            0.06 + 0.04 * math.sin(_pulseController.value * math.pi),
                        child: Container(
                          width: 300.r,
                          height: 300.r,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _oakEmerald,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                      Opacity(
                        opacity:
                            0.09 + 0.05 * math.cos(_pulseController.value * math.pi),
                        child: Container(
                          width: 220.r,
                          height: 220.r,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _oakEmerald.withAlpha(12),
                            border: Border.all(
                              color: _oakEmerald.withAlpha(90),
                              width: 1.2,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),

            // Centered Oakwood Residents logo & branding
            SafeArea(
              child: Column(
                children: [
                  const Spacer(),
                  Center(
                    child: FadeTransition(
                      opacity: _fadeAnim,
                      child: ScaleTransition(
                        scale: _scaleAnim,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 32.w),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Oakwood Tree + Wordmark Logo
                              Image.asset(
                                'assets/logo/oakwood-residents-logo.png',
                                width: 270.w,
                                fit: BoxFit.contain,
                              ),

                              SizedBox(height: 18.h),

                              // Residents Portal Pill Badge
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 18.w,
                                  vertical: 7.h,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFECFDF5),
                                  borderRadius: BorderRadius.circular(999.r),
                                  border: Border.all(
                                    color: _oakEmerald.withAlpha(75),
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  'OAKWOOD RESIDENTS',
                                  style: AppTypography.sans(
                                    fontSize: 12.sp,
                                    fontWeight: FontWeight.w700,
                                    color: _oakForest,
                                    letterSpacing: 2.2,
                                  ),
                                ),
                              ),

                              SizedBox(height: 12.h),

                              Text(
                                'Smart Gate Access & Community Portal',
                                textAlign: TextAlign.center,
                                style: AppTypography.sans(
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFF475569),
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),

                  // Subtle Emerald loading dots & footer
                  _PulsingDots(color: _oakEmerald),
                  SizedBox(height: 14.h),
                  Text(
                    'Oakwood Subdivision',
                    style: AppTypography.serif(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF475569),
                      letterSpacing: 0.8,
                    ),
                  ),
                  SizedBox(height: 28.h),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PulsingDots extends StatefulWidget {
  final Color color;

  const _PulsingDots({required this.color});

  @override
  State<_PulsingDots> createState() => _PulsingDotsState();
}

class _PulsingDotsState extends State<_PulsingDots>
    with TickerProviderStateMixin {
  late List<AnimationController> _controllers;
  late List<Animation<double>> _anims;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(
      3,
      (i) => AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 600),
      )..repeat(
          reverse: true,
          period: Duration(milliseconds: 600 + i * 150),
        ),
    );
    _anims = _controllers
        .map(
          (c) => Tween<double>(begin: 0.25, end: 1.0).animate(
            CurvedAnimation(parent: c, curve: Curves.easeInOut),
          ),
        )
        .toList();

    Future.delayed(const Duration(milliseconds: 0), () {
      if (mounted) _controllers[0].forward();
    });
    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted) _controllers[1].forward();
    });
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) _controllers[2].forward();
    });
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (i) {
        return AnimatedBuilder(
          animation: _anims[i],
          builder: (_, _) => Container(
            margin: EdgeInsets.symmetric(horizontal: 4.w),
            width: 8.r,
            height: 8.r,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color.withAlpha((255 * _anims[i].value).toInt()),
            ),
          ),
        );
      }),
    );
  }
}

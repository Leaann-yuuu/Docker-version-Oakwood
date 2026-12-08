import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/constants/app_colors.dart';
import '../../providers/guard_provider.dart';
import '../../providers/resident_provider.dart';

class GuardQrScannerDialog extends ConsumerStatefulWidget {
  const GuardQrScannerDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.78),
      builder: (_) => const GuardQrScannerDialog(),
    );
  }

  @override
  ConsumerState<GuardQrScannerDialog> createState() =>
      _GuardQrScannerDialogState();
}

class _GuardQrScannerDialogState extends ConsumerState<GuardQrScannerDialog> {
  final _manualCtrl = TextEditingController();
  bool _manualMode = false;
  bool _openGate = true;
  bool _verifying = false;
  bool? _resultValid;
  String? _resultTitle;
  String? _resultDetail;

  @override
  void dispose() {
    _manualCtrl.dispose();
    super.dispose();
  }

  Future<void> _verifyCode(String rawCode) async {
    if (_verifying || rawCode.trim().isEmpty) return;

    setState(() {
      _verifying = true;
      _resultValid = null;
    });

    try {
      HapticFeedback.mediumImpact();
      final service = ref.read(guardServiceProvider);
      final res =
          await service.verifyVisitorQr(rawCode.trim(), openGate: _openGate);
      ref.invalidate(guardVisitorRequestsProvider);
      ref.invalidate(gateStatusProvider);

      final req = res['request'] is Map ? res['request'] as Map : const {};
      final visitor = req['visitor'] is Map ? req['visitor'] as Map : const {};
      final resident =
          req['resident'] is Map ? req['resident'] as Map : const {};

      final vName = visitor['full_name']?.toString() ?? 'Visitor';
      final hName = resident['owner_name']?.toString() ?? 'Homeowner';

      if (mounted) {
        HapticFeedback.heavyImpact();
        setState(() {
          _resultValid = true;
          _resultTitle = 'VALID VISITOR QR PASS';
          _resultDetail =
              '${res['message'] ?? 'Verified'}\nVisitor: $vName • Host: $hName';
        });
      }
    } on DioException catch (e) {
      final data = e.response?.data;
      final msg = (data is Map && data['message'] != null)
          ? data['message'].toString()
          : 'Invalid or expired QR pass.';
      if (mounted) {
        setState(() {
          _resultValid = false;
          _resultTitle = 'INVALID QR PASS';
          _resultDetail = msg;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _resultValid = false;
          _resultTitle = 'VERIFICATION ERROR';
          _resultDetail = 'Unable to contact server.';
        });
      }
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF181C24) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF2B3240) : const Color(0xFFE5E7EB);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 20.h),
      child: Container(
        padding: EdgeInsets.all(16.r),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(22.r),
          border: Border.all(color: borderColor),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(Icons.qr_code_scanner_rounded,
                      color: AppColors.primary, size: 22.r),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      'Scan Visitor QR Pass',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        setState(() => _manualMode = !_manualMode),
                    child: Text(
                      _manualMode ? 'Camera' : 'Type Code',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded,
                        color: AppColors.textSecondary, size: 20.r),
                  ),
                ],
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Auto-Open Entrance Gate on Valid Pass',
                  style: TextStyle(
                    fontSize: 12.5.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                activeTrackColor: AppColors.primary,
                value: _openGate,
                onChanged: (v) => setState(() => _openGate = v),
              ),
              SizedBox(height: 8.h),
              if (!_manualMode)
                Container(
                  height: 230.h,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(color: AppColors.primary, width: 1.5),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _verifying
                      ? const Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        )
                      : MobileScanner(
                          onDetect: (capture) {
                            if (_verifying || _resultValid == true) return;
                            for (final barcode in capture.barcodes) {
                              final raw = barcode.rawValue;
                              if (raw != null && raw.trim().isNotEmpty) {
                                _verifyCode(raw);
                                break;
                              }
                            }
                          },
                        ),
                )
              else ...[
                TextField(
                  controller: _manualCtrl,
                  textCapitalization: TextCapitalization.characters,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: InputDecoration(
                    hintText: 'OAKWOOD-VP:42:A1B2C3D4E5',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                ),
                SizedBox(height: 10.h),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _verifying
                        ? null
                        : () => _verifyCode(_manualCtrl.text),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Verify Pass Code'),
                  ),
                ),
              ],
              if (_resultValid != null) ...[
                SizedBox(height: 14.h),
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(14.r),
                  decoration: BoxDecoration(
                    color: (_resultValid!
                            ? const Color(0xFF10B981)
                            : const Color(0xFFEF4444))
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14.r),
                    border: Border.all(
                      color: (_resultValid!
                              ? const Color(0xFF10B981)
                              : const Color(0xFFEF4444))
                          .withValues(alpha: 0.45),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _resultTitle ?? '',
                        style: TextStyle(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w800,
                          color: _resultValid!
                              ? const Color(0xFF10B981)
                              : const Color(0xFFEF4444),
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        _resultDetail ?? '',
                        style: TextStyle(fontSize: 12.sp, height: 1.4),
                      ),
                      if (_resultValid == true) ...[
                        SizedBox(height: 8.h),
                        TextButton(
                          onPressed: () =>
                              setState(() => _resultValid = null),
                          child: const Text('Scan Another Pass'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/plate_input_formatter.dart';
import '../../core/utils/toast_helper.dart';
import '../../providers/auth_provider.dart';
import '../../providers/resident_provider.dart';

class AddVehicleDialog extends ConsumerStatefulWidget {
  const AddVehicleDialog({super.key});

  static Future<bool?> show(BuildContext context) {
    return showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      barrierDismissible: true,
      builder: (_) => const AddVehicleDialog(),
    );
  }

  @override
  ConsumerState<AddVehicleDialog> createState() => _AddVehicleDialogState();
}

class _AddVehicleDialogState extends ConsumerState<AddVehicleDialog> {
  final _formKey = GlobalKey<FormState>();
  final _plateCtrl = TextEditingController();
  final _otherTypeCtrl = TextEditingController();
  final _colorCtrl = TextEditingController();
  final _picker = ImagePicker();

  static const List<String> _vehicleTypes = [
    'Sedan',
    'SUV',
    'Pickup',
    'Van',
    'Hatchback',
    'MPV',
    'Motorcycle',
    'Other',
  ];

  String _selectedType = 'Sedan';
  String? _orCrImagePath;
  String? _orCrError;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _plateCtrl.dispose();
    _otherTypeCtrl.dispose();
    _colorCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickOrCr(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 90,
      );
      if (picked != null && mounted) {
        setState(() {
          _orCrImagePath = picked.path;
          _orCrError = null;
        });
      }
    } catch (_) {
      if (mounted) {
        ToastHelper.showError(context, 'Unable to access camera or gallery.');
      }
    }
  }

  Future<void> _submit() async {
    final formValid = _formKey.currentState?.validate() ?? false;
    if (_orCrImagePath == null || _orCrImagePath!.isEmpty) {
      setState(() {
        _orCrError = 'Vehicle Registration (OR/CR) photo is required.';
      });
    }
    if (!formValid || _orCrImagePath == null || _orCrImagePath!.isEmpty) {
      return;
    }

    final effectiveModel = _selectedType == 'Other'
        ? _otherTypeCtrl.text.trim()
        : _selectedType;

    setState(() => _isSubmitting = true);
    try {
      final service = ref.read(residentServiceProvider);
      final res = await service.addVehicle(
        plateNumber: _plateCtrl.text.trim().toUpperCase(),
        carModel: effectiveModel,
        carColor: _colorCtrl.text.trim(),
        orCrImagePath: _orCrImagePath!,
      );

      ref.invalidate(myVehiclesProvider);
      await ref.read(authProvider.notifier).refresh();

      if (mounted) {
        ToastHelper.showSuccess(
          context,
          (res['message'] as String?) ??
              'Vehicle submitted with OR/CR for administrator approval.',
        );
        Navigator.of(context).pop(true);
      }
    } on DioException catch (e) {
      String msg = 'Failed to submit vehicle. Please try again.';
      final data = e.response?.data;
      if (data is Map) {
        if (data['errors'] is Map && (data['errors'] as Map).isNotEmpty) {
          final firstErr = (data['errors'] as Map).values.first;
          if (firstErr is List && firstErr.isNotEmpty) {
            msg = firstErr.first.toString();
          }
        } else if (data['message'] != null) {
          msg = data['message'].toString();
        }
      }
      if (mounted) {
        ToastHelper.showError(context, msg);
      }
    } catch (_) {
      if (mounted) {
        ToastHelper.showError(context, 'Something went wrong. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF181C24) : Colors.white;
    final borderColor = isDark ? const Color(0xFF2B3240) : const Color(0xFFE5E7EB);
    final textColor = isDark ? Colors.white : const Color(0xFF111827);
    final subTextColor = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 20.h),
      child: Container(
        constraints: BoxConstraints(maxHeight: 0.88.sh),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(color: borderColor),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Padding(
              padding: EdgeInsets.fromLTRB(18.w, 16.h, 12.w, 12.h),
              child: Row(
                children: [
                  Container(
                    width: 40.r,
                    height: 40.r,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Icon(
                      Icons.directions_car_filled_rounded,
                      color: AppColors.primary,
                      size: 21.r,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Register a Vehicle',
                          style: TextStyle(
                            color: textColor,
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          'Vehicle Registration (OR/CR) is required',
                          style: TextStyle(
                            color: subTextColor,
                            fontSize: 11.5.sp,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(false),
                    icon: Icon(Icons.close_rounded, color: subTextColor, size: 20.r),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: borderColor),

            // Body
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(18.r),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Security notice
                      Container(
                        padding: EdgeInsets.all(12.r),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: isDark ? 0.14 : 0.08),
                          borderRadius: BorderRadius.circular(12.r),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.verified_user_outlined,
                                color: AppColors.primary, size: 18.r),
                            SizedBox(width: 8.w),
                            Expanded(
                              child: Text(
                                'Upload a clear photo of your Official Receipt & Certificate of Registration (OR/CR). An administrator will verify it before automated gate access is enabled.',
                                style: TextStyle(
                                  color: isDark ? const Color(0xFFD1FAE5) : const Color(0xFF065F46),
                                  fontSize: 11.5.sp,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 16.h),

                      // Plate Number
                      _label('Plate Number *', textColor),
                      SizedBox(height: 6.h),
                      TextFormField(
                        controller: _plateCtrl,
                        inputFormatters: [PlateInputFormatter()],
                        textCapitalization: TextCapitalization.characters,
                        style: TextStyle(
                          color: textColor,
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.0,
                        ),
                        decoration: _inputDecoration(
                          hint: 'e.g. ABC 1234',
                          isDark: isDark,
                          borderColor: borderColor,
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Please enter your plate number';
                          }
                          if (val.trim().length < 4) {
                            return 'Enter a valid plate number';
                          }
                          return null;
                        },
                      ),
                      SizedBox(height: 14.h),

                      // Vehicle Type
                      _label('Vehicle Type / Model *', textColor),
                      SizedBox(height: 6.h),
                      DropdownButtonFormField<String>(
                        initialValue: _selectedType,
                        dropdownColor: bgColor,
                        style: TextStyle(color: textColor, fontSize: 14.sp),
                        decoration: _inputDecoration(
                          hint: 'Select vehicle type',
                          isDark: isDark,
                          borderColor: borderColor,
                        ),
                        items: _vehicleTypes
                            .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedType = val);
                        },
                      ),

                      if (_selectedType == 'Other') ...[
                        SizedBox(height: 10.h),
                        TextFormField(
                          controller: _otherTypeCtrl,
                          style: TextStyle(color: textColor, fontSize: 14.sp),
                          decoration: _inputDecoration(
                            hint: 'Specify vehicle model (e.g. Toyota Fortuner)',
                            isDark: isDark,
                            borderColor: borderColor,
                          ),
                          validator: (val) {
                            if (_selectedType == 'Other' &&
                                (val == null || val.trim().isEmpty)) {
                              return 'Please specify your vehicle model';
                            }
                            return null;
                          },
                        ),
                      ],
                      SizedBox(height: 14.h),

                      // Car Color
                      _label('Vehicle Color *', textColor),
                      SizedBox(height: 6.h),
                      TextFormField(
                        controller: _colorCtrl,
                        textCapitalization: TextCapitalization.words,
                        style: TextStyle(color: textColor, fontSize: 14.sp),
                        decoration: _inputDecoration(
                          hint: 'e.g. Pearl White, Silver, Black',
                          isDark: isDark,
                          borderColor: borderColor,
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Please enter your vehicle color';
                          }
                          return null;
                        },
                      ),
                      SizedBox(height: 16.h),

                      // Required OR/CR Upload
                      _label('Vehicle Registration (OR/CR) Photo *', textColor),
                      SizedBox(height: 6.h),
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(12.r),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF11141B)
                              : const Color(0xFFF9FAFB),
                          borderRadius: BorderRadius.circular(14.r),
                          border: Border.all(
                            color: _orCrError != null
                                ? const Color(0xFFEF4444)
                                : (_orCrImagePath != null
                                    ? AppColors.primary
                                    : borderColor),
                            width: _orCrImagePath != null ? 1.4 : 1.0,
                          ),
                        ),
                        child: Column(
                          children: [
                            if (_orCrImagePath != null) ...[
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10.r),
                                child: Image.file(
                                  File(_orCrImagePath!),
                                  height: 150.h,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              SizedBox(height: 10.h),
                            ] else ...[
                              Icon(
                                Icons.description_outlined,
                                size: 32.r,
                                color: subTextColor,
                              ),
                              SizedBox(height: 6.h),
                              Text(
                                'No OR/CR photo selected yet',
                                style: TextStyle(
                                  color: subTextColor,
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              SizedBox(height: 10.h),
                            ],
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _isSubmitting
                                        ? null
                                        : () => _pickOrCr(ImageSource.camera),
                                    icon: Icon(Icons.camera_alt_rounded, size: 16.r),
                                    label: Text(
                                      'Camera',
                                      style: TextStyle(fontSize: 12.sp),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: textColor,
                                      side: BorderSide(color: borderColor),
                                      padding: EdgeInsets.symmetric(vertical: 10.h),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10.r),
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(width: 10.w),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _isSubmitting
                                        ? null
                                        : () => _pickOrCr(ImageSource.gallery),
                                    icon: Icon(Icons.photo_library_rounded, size: 16.r),
                                    label: Text(
                                      'Gallery',
                                      style: TextStyle(fontSize: 12.sp),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: textColor,
                                      side: BorderSide(color: borderColor),
                                      padding: EdgeInsets.symmetric(vertical: 10.h),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10.r),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (_orCrError != null) ...[
                        SizedBox(height: 6.h),
                        Text(
                          _orCrError!,
                          style: TextStyle(
                            color: const Color(0xFFEF4444),
                            fontSize: 11.5.sp,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

            // Footer buttons
            Divider(height: 1, color: borderColor),
            Padding(
              padding: EdgeInsets.fromLTRB(18.w, 12.h, 18.w, 14.h),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: subTextColor,
                        side: BorderSide(color: borderColor),
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      child: Text('Cancel', style: TextStyle(fontSize: 13.sp)),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      child: _isSubmitting
                          ? SizedBox(
                              width: 18.r,
                              height: 18.r,
                              child: const CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              'Submit Vehicle',
                              style: TextStyle(
                                fontSize: 13.5.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String text, Color color) => Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12.sp,
          fontWeight: FontWeight.w600,
        ),
      );

  InputDecoration _inputDecoration({
    required String hint,
    required bool isDark,
    required Color borderColor,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: isDark ? const Color(0xFF6B7280) : const Color(0xFF9CA3AF),
        fontSize: 13.sp,
      ),
      filled: true,
      fillColor: isDark ? const Color(0xFF11141B) : const Color(0xFFF9FAFB),
      contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: BorderSide(color: AppColors.primary, width: 1.4),
      ),
    );
  }
}

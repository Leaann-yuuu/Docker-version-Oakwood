import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/plate_input_formatter.dart';
import '../../core/utils/toast_helper.dart';
import '../../providers/guard_provider.dart';

class GuardWalkinDialog extends ConsumerStatefulWidget {
  const GuardWalkinDialog({super.key});

  static Future<bool?> show(BuildContext context) {
    return showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (_) => const GuardWalkinDialog(),
    );
  }

  @override
  ConsumerState<GuardWalkinDialog> createState() => _GuardWalkinDialogState();
}

class _GuardWalkinDialogState extends ConsumerState<GuardWalkinDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _plateCtrl = TextEditingController();
  final _purposeCtrl = TextEditingController();
  final _remarksCtrl = TextEditingController();

  int? _selectedResidentId;
  String _vehicleType = 'Sedan';
  bool _submitting = false;

  static const List<String> _vehicleTypes = [
    'Sedan',
    'SUV',
    'Motorcycle',
    'Delivery Van / Truck',
    'Pickup',
    'Walk-in (On Foot)',
    'Other',
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _contactCtrl.dispose();
    _plateCtrl.dispose();
    _purposeCtrl.dispose();
    _remarksCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedResidentId == null) {
      ToastHelper.showError(context, 'Please select the homeowner to visit.');
      return;
    }

    final now = DateTime.now();
    final dateStr =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final hour12 = now.hour % 12 == 0 ? 12 : now.hour % 12;
    final amPm = now.hour >= 12 ? 'PM' : 'AM';
    final timeStr =
        '${hour12.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} $amPm';

    setState(() => _submitting = true);
    try {
      final service = ref.read(guardServiceProvider);
      final plate = _plateCtrl.text.trim().isEmpty
          ? 'WALK-IN'
          : _plateCtrl.text.trim().toUpperCase();

      final res = await service.createWalkinVisitor({
        'full_name': _nameCtrl.text.trim(),
        'contact_number': _contactCtrl.text.trim(),
        'resident_id': _selectedResidentId,
        'visit_date': dateStr,
        'visit_time': timeStr,
        'purpose': _purposeCtrl.text.trim(),
        'vehicle_plate': plate,
        'vehicle_type': _vehicleType,
        if (_remarksCtrl.text.trim().isNotEmpty)
          'guard_remarks': _remarksCtrl.text.trim(),
      });

      ref.invalidate(guardVisitorRequestsProvider);

      if (mounted) {
        ToastHelper.showSuccess(
          context,
          (res['message'] as String?) ??
              'Walk-in alert sent directly to homeowner!',
        );
        Navigator.of(context).pop(true);
      }
    } on DioException catch (e) {
      final data = e.response?.data;
      String msg = 'Failed to log walk-in visitor.';
      if (data is Map && data['message'] != null) {
        msg = data['message'].toString();
      }
      if (mounted) ToastHelper.showError(context, msg);
    } catch (_) {
      if (mounted) ToastHelper.showError(context, 'Something went wrong.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final residentsAsync = ref.watch(guardResidentsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF181C24) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF2B3240) : const Color(0xFFE5E7EB);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 20.h),
      child: Container(
        constraints: BoxConstraints(maxHeight: 0.88.sh),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(18.w, 14.h, 10.w, 10.h),
              child: Row(
                children: [
                  Icon(Icons.person_add_alt_1_rounded,
                      color: AppColors.primary, size: 22.r),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Log Walk-In Visitor',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Pushes confirmation alert ONLY to the selected homeowner',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11.sp,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _submitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                    icon: Icon(Icons.close_rounded,
                        color: AppColors.textSecondary, size: 20.r),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: borderColor),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(16.r),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Host Homeowner *',
                          style: TextStyle(
                              fontSize: 12.sp, fontWeight: FontWeight.w700)),
                      SizedBox(height: 6.h),
                      residentsAsync.when(
                        loading: () => const LinearProgressIndicator(),
                        error: (_, _) => Text(
                          'Unable to load homeowners list.',
                          style: TextStyle(
                              color: const Color(0xFFEF4444), fontSize: 12.sp),
                        ),
                        data: (residents) => DropdownButtonFormField<int>(
                          initialValue: _selectedResidentId,
                          isExpanded: true,
                          dropdownColor: bgColor,
                          decoration: _dec('Select homeowner to visit',
                              isDark: isDark, borderColor: borderColor),
                          items: residents.map((r) {
                            final id = (r['user_id'] as num?)?.toInt() ?? 0;
                            final name = r['name']?.toString() ?? 'Resident';
                            final addr = r['address']?.toString() ?? '';
                            return DropdownMenuItem<int>(
                              value: id,
                              child: Text(
                                addr.isNotEmpty ? '$name ($addr)' : name,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 13.sp),
                              ),
                            );
                          }).toList(),
                          onChanged: (val) =>
                              setState(() => _selectedResidentId = val),
                          validator: (v) =>
                              v == null ? 'Select a homeowner' : null,
                        ),
                      ),
                      SizedBox(height: 12.h),
                      Text('Visitor Full Name *',
                          style: TextStyle(
                              fontSize: 12.sp, fontWeight: FontWeight.w700)),
                      SizedBox(height: 6.h),
                      TextFormField(
                        controller: _nameCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: _dec('e.g. Marco Reyes',
                            isDark: isDark, borderColor: borderColor),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      SizedBox(height: 12.h),
                      Text('Contact Number *',
                          style: TextStyle(
                              fontSize: 12.sp, fontWeight: FontWeight.w700)),
                      SizedBox(height: 6.h),
                      TextFormField(
                        controller: _contactCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: _dec('09171234567',
                            isDark: isDark, borderColor: borderColor),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      SizedBox(height: 12.h),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Plate (or WALK-IN)',
                                    style: TextStyle(
                                        fontSize: 12.sp,
                                        fontWeight: FontWeight.w700)),
                                SizedBox(height: 6.h),
                                TextFormField(
                                  controller: _plateCtrl,
                                  inputFormatters: [PlateInputFormatter()],
                                  textCapitalization:
                                      TextCapitalization.characters,
                                  decoration: _dec('ABC 1234',
                                      isDark: isDark, borderColor: borderColor),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(width: 10.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Vehicle Type',
                                    style: TextStyle(
                                        fontSize: 12.sp,
                                        fontWeight: FontWeight.w700)),
                                SizedBox(height: 6.h),
                                DropdownButtonFormField<String>(
                                  initialValue: _vehicleType,
                                  isExpanded: true,
                                  dropdownColor: bgColor,
                                  decoration: _dec('Type',
                                      isDark: isDark, borderColor: borderColor),
                                  items: _vehicleTypes
                                      .map((t) => DropdownMenuItem(
                                            value: t,
                                            child: Text(t,
                                                overflow: TextOverflow.ellipsis,
                                                style:
                                                    TextStyle(fontSize: 12.sp)),
                                          ))
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) {
                                      setState(() => _vehicleType = v);
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 12.h),
                      Text('Purpose of Visit *',
                          style: TextStyle(
                              fontSize: 12.sp, fontWeight: FontWeight.w700)),
                      SizedBox(height: 6.h),
                      TextFormField(
                        controller: _purposeCtrl,
                        decoration: _dec('e.g. GrabFood Delivery, Relative Visit',
                            isDark: isDark, borderColor: borderColor),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      SizedBox(height: 12.h),
                      Text('Guard Notes (Optional)',
                          style: TextStyle(
                              fontSize: 12.sp, fontWeight: FontWeight.w700)),
                      SizedBox(height: 6.h),
                      TextFormField(
                        controller: _remarksCtrl,
                        decoration: _dec('ID checked at gate',
                            isDark: isDark, borderColor: borderColor),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Divider(height: 1, color: borderColor),
            Padding(
              padding: EdgeInsets.all(14.r),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _submitting
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: const Text('Cancel'),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: _submitting ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                      ),
                      child: _submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Notify Homeowner'),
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

  InputDecoration _dec(String hint,
      {required bool isDark, required Color borderColor}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontSize: 12.sp, color: AppColors.textSecondary),
      filled: true,
      fillColor: isDark ? const Color(0xFF11141B) : const Color(0xFFF9FAFB),
      contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 11.h),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10.r),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10.r),
        borderSide: BorderSide(color: borderColor),
      ),
    );
  }
}

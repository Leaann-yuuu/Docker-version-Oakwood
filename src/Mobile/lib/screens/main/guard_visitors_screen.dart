import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/toast_helper.dart';
import '../../providers/guard_provider.dart';
import '../../widgets/modals/guard_qr_scanner_dialog.dart';
import '../../widgets/modals/guard_walkin_dialog.dart';

class GuardVisitorsScreen extends ConsumerStatefulWidget {
  const GuardVisitorsScreen({super.key});

  @override
  ConsumerState<GuardVisitorsScreen> createState() =>
      _GuardVisitorsScreenState();
}

class _GuardVisitorsScreenState extends ConsumerState<GuardVisitorsScreen> {
  int? _busyId;

  Future<void> _review(int requestId, String decision) async {
    setState(() => _busyId = requestId);
    try {
      final service = ref.read(guardServiceProvider);
      await service.reviewVisitorRequest(requestId, decision);
      ref.invalidate(guardVisitorRequestsProvider);
      if (mounted) {
        ToastHelper.showSuccess(
          context,
          'Visitor request ${decision.toLowerCase()}.',
        );
      }
    } catch (_) {
      if (mounted) {
        ToastHelper.showError(context, 'Failed to review visitor request.');
      }
    } finally {
      if (mounted) {
        setState(() => _busyId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final reqsAsync = ref.watch(guardVisitorRequestsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => ref.invalidate(guardVisitorRequestsProvider),
          child: Padding(
            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 100.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Visitor Approvals',
                            style: TextStyle(
                              fontSize: 20.sp,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            'Approve or deny resident pre-registered visitors',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12.sp,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () =>
                          ref.invalidate(guardVisitorRequestsProvider),
                      icon: Icon(Icons.refresh_rounded, size: 22.r),
                    ),
                  ],
                ),
                SizedBox(height: 12.h),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => GuardWalkinDialog.show(context),
                        icon: Icon(Icons.person_add_alt_1_rounded, size: 17.r),
                        label: Text(
                          '+ Walk-In Visitor',
                          style: TextStyle(
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(vertical: 11.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => GuardQrScannerDialog.show(context),
                        icon: Icon(Icons.qr_code_scanner_rounded, size: 17.r),
                        label: Text(
                          'Scan QR Pass',
                          style: TextStyle(
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: BorderSide(color: AppColors.primary),
                          padding: EdgeInsets.symmetric(vertical: 11.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12.h),
                Expanded(
                  child: reqsAsync.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (_, _) => Center(
                      child: Text(
                        'Unable to load visitor requests.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                    data: (items) {
                      if (items.isEmpty) {
                        return ListView(
                          children: [
                            SizedBox(height: 80.h),
                            Center(
                              child: Text(
                                'No visitor requests found.',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 13.sp,
                                ),
                              ),
                            ),
                          ],
                        );
                      }

                      return ListView.separated(
                        itemCount: items.length,
                        separatorBuilder: (_, _) => SizedBox(height: 10.h),
                        itemBuilder: (context, index) {
                          final item = items[index];
                          final id = (item['request_id'] as num?)?.toInt() ?? 0;
                          final status =
                              (item['status'] as String? ?? 'PENDING')
                                  .toUpperCase();
                          final visitor = item['visitor'] is Map
                              ? item['visitor'] as Map
                              : const {};
                          final resident = item['resident'] is Map
                              ? item['resident'] as Map
                              : const {};
                          final visitorName =
                              visitor['full_name']?.toString() ?? 'Visitor';
                          final plate =
                              visitor['vehicle_plate']?.toString() ?? '-';
                          final hostName = resident['owner_name']?.toString() ??
                              '${resident['first_name'] ?? ''} ${resident['last_name'] ?? ''}'
                                  .trim();
                          final purpose = item['purpose']?.toString() ?? '';
                          final visitDate =
                              item['visit_date']?.toString() ?? '';
                          final isPending = status == 'PENDING';
                          final isBusy = _busyId == id;

                          return Container(
                            padding: EdgeInsets.all(14.r),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF181C24)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(16.r),
                              border: Border.all(
                                color: isDark
                                    ? const Color(0xFF2B3240)
                                    : const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        visitorName,
                                        style: TextStyle(
                                          fontSize: 14.5.sp,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: EdgeInsets.symmetric(
                                          horizontal: 9.w, vertical: 3.h),
                                      decoration: BoxDecoration(
                                        color: (isPending
                                                ? const Color(0xFFF59E0B)
                                                : (status == 'APPROVED' ||
                                                        status == 'CONFIRMED'
                                                    ? const Color(0xFF10B981)
                                                    : const Color(0xFFEF4444)))
                                            .withValues(alpha: 0.15),
                                        borderRadius:
                                            BorderRadius.circular(20.r),
                                      ),
                                      child: Text(
                                        status,
                                        style: TextStyle(
                                          fontSize: 10.sp,
                                          fontWeight: FontWeight.w800,
                                          color: isPending
                                              ? const Color(0xFFF59E0B)
                                              : (status == 'APPROVED' ||
                                                      status == 'CONFIRMED'
                                                  ? const Color(0xFF10B981)
                                                  : const Color(0xFFEF4444)),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 6.h),
                                Text(
                                  'Host: ${hostName.isNotEmpty ? hostName : 'Resident'} • Plate: $plate',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                if (purpose.isNotEmpty || visitDate.isNotEmpty)
                                  Padding(
                                    padding: EdgeInsets.only(top: 3.h),
                                    child: Text(
                                      'Date: $visitDate${purpose.isNotEmpty ? " • $purpose" : ""}',
                                      style: TextStyle(
                                        fontSize: 11.5.sp,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                if (isPending && id > 0) ...[
                                  SizedBox(height: 10.h),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: isBusy
                                              ? null
                                              : () => _review(id, 'DENIED'),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor:
                                                const Color(0xFFEF4444),
                                            side: BorderSide(
                                              color: const Color(0xFFEF4444)
                                                  .withValues(alpha: 0.45),
                                            ),
                                          ),
                                          child: const Text('Deny'),
                                        ),
                                      ),
                                      SizedBox(width: 10.w),
                                      Expanded(
                                        child: ElevatedButton(
                                          onPressed: isBusy
                                              ? null
                                              : () => _review(id, 'APPROVED'),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppColors.primary,
                                            foregroundColor: Colors.white,
                                          ),
                                          child: isBusy
                                              ? const SizedBox(
                                                  width: 16,
                                                  height: 16,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color: Colors.white,
                                                  ),
                                                )
                                              : const Text('Approve'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/constants/api_constants.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/toast_helper.dart';
import '../../models/gate_log_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/guard_provider.dart';
import '../../providers/resident_provider.dart';
import '../../widgets/live_clock_badge.dart';
import '../../widgets/modals/guard_qr_scanner_dialog.dart';

class GuardGateRemoteScreen extends ConsumerStatefulWidget {
  final bool isActive;

  const GuardGateRemoteScreen({super.key, this.isActive = true});

  @override
  ConsumerState<GuardGateRemoteScreen> createState() =>
      _GuardGateRemoteScreenState();
}

class _GuardGateRemoteScreenState extends ConsumerState<GuardGateRemoteScreen> {
  String _selectedGate = 'entrance';
  String _selectedReason = 'Manual Override';
  final _plateCtrl = TextEditingController();
  bool _isSending = false;
  int _snapshotTick = DateTime.now().millisecondsSinceEpoch;
  String? _lastActionBanner;
  bool _lastActionSuccess = true;

  static const List<String> _quickReasons = [
    'Manual Override',
    'Walk-in Approved',
    'Delivery / Courier',
    'Resident No Plate',
    'Emergency Vehicle',
  ];

  @override
  void dispose() {
    _plateCtrl.dispose();
    super.dispose();
  }

  void _refreshAll() {
    setState(() {
      _snapshotTick = DateTime.now().millisecondsSinceEpoch;
    });
    ref.invalidate(gateStatusProvider);
    ref.invalidate(guardRemoteHistoryProvider);
  }

  Future<void> _sendCommand(String action) async {
    if (_isSending) return;

    if (action == 'hold_open') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Hold Gate Open?'),
          content: Text(
            'The ${_selectedGate.toUpperCase()} barrier will stay open until you manually tap "Close Gate". Continue?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF59E0B),
                foregroundColor: Colors.white,
              ),
              child: const Text('Hold Open'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    setState(() => _isSending = true);
    try {
      HapticFeedback.heavyImpact();
      final service = ref.read(guardServiceProvider);
      final res = await service.triggerGateRemote(
        gate: _selectedGate,
        action: action,
        reason: _selectedReason,
        plateNumber: _plateCtrl.text.trim(),
      );

      ref.invalidate(gateStatusProvider);
      ref.invalidate(guardRemoteHistoryProvider);
      _plateCtrl.clear();

      final msg = (res['message'] as String?) ?? 'Gate command executed.';
      final arduinoLive = res['arduino_connected'] == true;
      final dispatched = res['bridge_dispatched'] == true;

      if (mounted) {
        setState(() {
          _lastActionSuccess = true;
          _lastActionBanner = dispatched
              ? '$msg (${arduinoLive ? "Arduino Hardware Live" : "Simulation Mode"})'
              : '$msg (Synced via Backend)';
        });
        ToastHelper.showSuccess(context, msg);
      }
    } on DioException catch (e) {
      String msg = 'Failed to trigger gate command.';
      final data = e.response?.data;
      if (data is Map && data['message'] != null) {
        msg = data['message'].toString();
      }
      if (mounted) {
        setState(() {
          _lastActionSuccess = false;
          _lastActionBanner = msg;
        });
        ToastHelper.showError(context, msg);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _lastActionSuccess = false;
          _lastActionBanner = 'Network error while contacting guardhouse gate.';
        });
        ToastHelper.showError(context, 'Network error contacting guardhouse.');
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).value;
    final gateStatusAsync = ref.watch(gateStatusProvider);
    final historyAsync = ref.watch(guardRemoteHistoryProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final gateData = gateStatusAsync.value ?? const <String, dynamic>{};
    final gateStatus = (gateData['gate_status'] as String? ?? 'closed').toLowerCase();
    final sensorStatus = (gateData['sensor_status'] as String? ?? 'offline').toLowerCase();
    final isOpen = gateStatus == 'open';

    final snapshotUrl = _selectedGate == 'exit'
        ? '${ApiConstants.domain}/snapshot/exit?_t=$_snapshotTick'
        : '${ApiConstants.domain}/snapshot?_t=$_snapshotTick';

    final historyList = historyAsync.value ?? const <GateLogModel>[];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => _refreshAll(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 108.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Guard Header ─────────────────────────────────────────
                Container(
                  padding: EdgeInsets.all(16.r),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isDark
                          ? const [Color(0xFF064E3B), Color(0xFF0F172A)]
                          : const [Color(0xFF065F46), Color(0xFF059669)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20.r),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF059669).withValues(alpha: 0.25),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 10.w, vertical: 4.h),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(20.r),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.sensors_rounded,
                                    color: const Color(0xFF6EE7B7), size: 14.r),
                                SizedBox(width: 5.w),
                                Text(
                                  'GUARD DIGITAL RFID',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5.sp,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          const LiveClockBadge(),
                        ],
                      ),
                      SizedBox(height: 12.h),
                      Text(
                        user?.name.isNotEmpty == true
                            ? 'Officer ${user!.name}'
                            : 'Guardhouse Mobile Remote',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 19.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        'Mobile substitute for guardhouse RFID barrier cards',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 12.sp,
                        ),
                      ),
                      SizedBox(height: 12.h),
                      Row(
                        children: [
                          _statusPill(
                            label: isOpen ? 'BARRIER OPEN' : 'BARRIER CLOSED',
                            color: isOpen
                                ? const Color(0xFF34D399)
                                : const Color(0xFFFBBF24),
                          ),
                          SizedBox(width: 8.w),
                          _statusPill(
                            label: 'IR: ${sensorStatus.toUpperCase()}',
                            color: sensorStatus == 'online'
                                ? const Color(0xFF60A5FA)
                                : const Color(0xFF9CA3AF),
                          ),
                          const Spacer(),
                          IconButton(
                            onPressed: _refreshAll,
                            tooltip: 'Refresh Status & Camera',
                            icon: Icon(Icons.refresh_rounded,
                                color: Colors.white, size: 20.r),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                if (_lastActionBanner != null) ...[
                  SizedBox(height: 12.h),
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                    decoration: BoxDecoration(
                      color: _lastActionSuccess
                          ? const Color(0xFF10B981).withValues(alpha: 0.14)
                          : const Color(0xFFEF4444).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14.r),
                      border: Border.all(
                        color: _lastActionSuccess
                            ? const Color(0xFF10B981).withValues(alpha: 0.45)
                            : const Color(0xFFEF4444).withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _lastActionSuccess
                              ? Icons.check_circle_rounded
                              : Icons.error_outline_rounded,
                          color: _lastActionSuccess
                              ? const Color(0xFF10B981)
                              : const Color(0xFFEF4444),
                          size: 18.r,
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Text(
                            _lastActionBanner!,
                            style: TextStyle(
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF111827),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                SizedBox(height: 14.h),

                // ── Gate Selector ────────────────────────────────────────
                Container(
                  padding: EdgeInsets.all(4.r),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF181C24)
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(14.r),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFF2B3240)
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Row(
                    children: [
                      _gateTab(
                        id: 'entrance',
                        label: 'Entrance Gate',
                        icon: Icons.login_rounded,
                        isDark: isDark,
                      ),
                      _gateTab(
                        id: 'exit',
                        label: 'Exit Gate',
                        icon: Icons.logout_rounded,
                        isDark: isDark,
                      ),
                    ],
                  ),
                ),

                SizedBox(height: 12.h),

                // ── Live Camera Preview ──────────────────────────────────
                GestureDetector(
                  onTap: () => setState(
                    () => _snapshotTick = DateTime.now().millisecondsSinceEpoch,
                  ),
                  child: Container(
                    height: 165.h,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF11141B)
                          : const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(16.r),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF2B3240)
                            : const Color(0xFFCBD5E1),
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.network(
                          snapshotUrl,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                          errorBuilder: (_, _, _) => Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.videocam_off_outlined,
                                    color: Colors.white54, size: 32.r),
                                SizedBox(height: 6.h),
                                Text(
                                  'Tap to refresh ${_selectedGate.toUpperCase()} camera view',
                                  style: TextStyle(
                                    color: Colors.white60,
                                    fontSize: 11.5.sp,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          top: 10.h,
                          left: 10.w,
                          child: Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 9.w, vertical: 4.h),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(8.r),
                            ),
                            child: Text(
                              '${_selectedGate.toUpperCase()} CAMERA • TAP TO REFRESH',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                SizedBox(height: 14.h),

                // ── Quick Reason Chips + Optional Plate ──────────────────
                Text(
                  'Quick Reason Tag',
                  style: TextStyle(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
                SizedBox(height: 8.h),
                Wrap(
                  spacing: 8.w,
                  runSpacing: 8.h,
                  children: _quickReasons.map((reason) {
                    final selected = _selectedReason == reason;
                    return ChoiceChip(
                      label: Text(
                        reason,
                        style: TextStyle(
                          fontSize: 11.5.sp,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected
                              ? Colors.white
                              : (isDark ? Colors.white70 : Colors.black87),
                        ),
                      ),
                      selected: selected,
                      selectedColor: AppColors.primary,
                      backgroundColor: isDark
                          ? const Color(0xFF1E232D)
                          : const Color(0xFFF1F5F9),
                      side: BorderSide(
                        color: selected
                            ? AppColors.primary
                            : (isDark
                                ? const Color(0xFF2B3240)
                                : const Color(0xFFE2E8F0)),
                      ),
                      onSelected: (_) =>
                          setState(() => _selectedReason = reason),
                    );
                  }).toList(),
                ),

                SizedBox(height: 12.h),
                TextField(
                  controller: _plateCtrl,
                  textCapitalization: TextCapitalization.characters,
                  style: TextStyle(
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Optional plate number for audit log (e.g. ABC 1234)',
                    hintStyle: TextStyle(fontSize: 12.sp),
                    prefixIcon: Icon(Icons.directions_car_outlined, size: 19.r),
                    filled: true,
                    fillColor: isDark
                        ? const Color(0xFF181C24)
                        : Colors.white,
                    contentPadding: EdgeInsets.symmetric(
                        horizontal: 14.w, vertical: 12.h),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12.r),
                      borderSide: BorderSide(
                        color: isDark
                            ? const Color(0xFF2B3240)
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                  ),
                ),

                SizedBox(height: 16.h),

                // ── Slide-to-Open RFID Swipe Bar ─────────────────────────
                _SlideToOpenBar(
                  gateLabel: _selectedGate == 'exit'
                      ? 'SLIDE TO OPEN EXIT GATE'
                      : 'SLIDE TO OPEN ENTRANCE GATE',
                  isBusy: _isSending,
                  onTriggered: () => _sendCommand('open_cycle'),
                ),

                SizedBox(height: 10.h),

                // ── Secondary Hold Open / Force Close Row ────────────────
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isSending
                            ? null
                            : () => _sendCommand('hold_open'),
                        icon: Icon(Icons.lock_open_rounded, size: 17.r),
                        label: Text(
                          'Hold Open',
                          style: TextStyle(
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFF59E0B),
                          side: BorderSide(
                            color:
                                const Color(0xFFF59E0B).withValues(alpha: 0.55),
                          ),
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed:
                            _isSending ? null : () => _sendCommand('close'),
                        icon: Icon(Icons.lock_rounded, size: 17.r),
                        label: Text(
                          'Close Gate',
                          style: TextStyle(
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFEF4444),
                          side: BorderSide(
                            color:
                                const Color(0xFFEF4444).withValues(alpha: 0.55),
                          ),
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                SizedBox(height: 10.h),

                // ── Quick QR Pass Scanner ────────────────────────────────
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => GuardQrScannerDialog.show(context),
                    icon: Icon(Icons.qr_code_scanner_rounded, size: 18.r),
                    label: Text(
                      'Scan Visitor QR Pass (Gate Fallback)',
                      style: TextStyle(
                        fontSize: 12.5.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: BorderSide(
                          color: AppColors.primary.withValues(alpha: 0.6)),
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                  ),
                ),

                SizedBox(height: 20.h),

                // ── Recent Guard Remote Audit Log ────────────────────────
                Text(
                  'Recent Guard Remote Opens',
                  style: TextStyle(
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 8.h),
                if (historyList.isEmpty)
                  Container(
                    padding: EdgeInsets.all(14.r),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF181C24) : Colors.white,
                      borderRadius: BorderRadius.circular(14.r),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF2B3240)
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Text(
                      'No mobile gate opens recorded yet.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.sp,
                      ),
                    ),
                  )
                else
                  ...historyList.take(5).map(
                        (log) => Container(
                          margin: EdgeInsets.only(bottom: 8.h),
                          padding: EdgeInsets.all(12.r),
                          decoration: BoxDecoration(
                            color:
                                isDark ? const Color(0xFF181C24) : Colors.white,
                            borderRadius: BorderRadius.circular(12.r),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFF2B3240)
                                  : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: EdgeInsets.symmetric(
                                    horizontal: 8.w, vertical: 4.h),
                                decoration: BoxDecoration(
                                  color: (log.direction == 'OUT'
                                          ? const Color(0xFF3B82F6)
                                          : const Color(0xFF10B981))
                                      .withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8.r),
                                ),
                                child: Text(
                                  log.direction,
                                  style: TextStyle(
                                    fontSize: 10.5.sp,
                                    fontWeight: FontWeight.w800,
                                    color: log.direction == 'OUT'
                                        ? const Color(0xFF3B82F6)
                                        : const Color(0xFF10B981),
                                  ),
                                ),
                              ),
                              SizedBox(width: 10.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${log.direction == 'OUT' ? 'Exit Gate' : 'Entrance Gate'} Opened',
                                      style: TextStyle(
                                        fontSize: 12.5.sp,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      '${log.plateNumber ?? 'GUARD-RFID'} • ${log.loggedAt}',
                                      style: TextStyle(
                                        fontSize: 11.sp,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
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

  Widget _statusPill({required String label, required Color color}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: Colors.white,
          fontSize: 10.5.sp,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _gateTab({
    required String id,
    required String label,
    required IconData icon,
    required bool isDark,
  }) {
    final active = _selectedGate == id;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() {
          _selectedGate = id;
          _snapshotTick = DateTime.now().millisecondsSinceEpoch;
        }),
        child: Container(
          padding: EdgeInsets.symmetric(vertical: 11.h),
          decoration: BoxDecoration(
            color: active
                ? AppColors.primary
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10.r),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16.r,
                color: active
                    ? Colors.white
                    : (isDark ? Colors.white70 : Colors.black54),
              ),
              SizedBox(width: 6.w),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w700,
                  color: active
                      ? Colors.white
                      : (isDark ? Colors.white70 : Colors.black87),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlideToOpenBar extends StatefulWidget {
  final String gateLabel;
  final bool isBusy;
  final Future<void> Function() onTriggered;

  const _SlideToOpenBar({
    required this.gateLabel,
    required this.isBusy,
    required this.onTriggered,
  });

  @override
  State<_SlideToOpenBar> createState() => _SlideToOpenBarState();
}

class _SlideToOpenBarState extends State<_SlideToOpenBar> {
  double _dragPercent = 0.0;

  @override
  Widget build(BuildContext context) {
    final trackHeight = 60.h;
    final thumbSize = 52.r;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxTravel =
            (constraints.maxWidth - thumbSize - 8.w).clamp(40.0, 600.0);

        return Container(
          height: trackHeight,
          padding: EdgeInsets.all(4.r),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF065F46), Color(0xFF059669)],
            ),
            borderRadius: BorderRadius.circular(18.r),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF059669).withValues(alpha: 0.35),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Center(
                child: widget.isBusy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        widget.gateLabel,
                        style: TextStyle(
                          color: Colors.white.withValues(
                              alpha: (1.0 - _dragPercent * 0.7).clamp(0.2, 1.0)),
                          fontSize: 12.5.sp,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                        ),
                      ),
              ),
              if (!widget.isBusy)
                Positioned(
                  left: _dragPercent * maxTravel,
                  child: GestureDetector(
                    onHorizontalDragUpdate: (details) {
                      setState(() {
                        _dragPercent = ((_dragPercent * maxTravel +
                                    details.delta.dx) /
                                maxTravel)
                            .clamp(0.0, 1.0);
                      });
                    },
                    onHorizontalDragEnd: (_) async {
                      if (_dragPercent >= 0.80) {
                        setState(() => _dragPercent = 1.0);
                        await widget.onTriggered();
                      }
                      if (mounted) {
                        setState(() => _dragPercent = 0.0);
                      }
                    },
                    onHorizontalDragCancel: () {
                      setState(() => _dragPercent = 0.0);
                    },
                    child: Container(
                      width: thumbSize,
                      height: thumbSize,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14.r),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.double_arrow_rounded,
                        color: const Color(0xFF059669),
                        size: 26.r,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

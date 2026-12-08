import 'package:dio/dio.dart';

import '../core/constants/api_constants.dart';
import '../models/gate_log_model.dart';

class GuardService {
  final Dio _dio;

  GuardService(this._dio);

  Future<Map<String, dynamic>> triggerGateRemote({
    required String gate,
    required String action,
    String? reason,
    String? plateNumber,
  }) async {
    final res = await _dio.post(
      ApiConstants.guardRemoteGate,
      data: {
        'gate': gate,
        'action': action,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
        if (plateNumber != null && plateNumber.trim().isNotEmpty)
          'plate_number': plateNumber.trim().toUpperCase(),
      },
    );
    return res.data as Map<String, dynamic>;
  }

  Future<List<GateLogModel>> getRemoteHistory() async {
    try {
      final res = await _dio.get(ApiConstants.guardRemoteHistory);
      final data = res.data;
      final List rawList = (data is Map && data['history'] is List)
          ? data['history'] as List
          : const [];
      return rawList
          .map((e) => GateLogModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getGuardVisitorRequests() async {
    try {
      final res = await _dio.get(ApiConstants.guardVisitorRequests);
      final data = res.data;
      List rawList = [];
      if (data is Map && data['requests'] != null) {
        if (data['requests']['data'] is List) {
          rawList = data['requests']['data'] as List;
        } else if (data['requests'] is List) {
          rawList = data['requests'] as List;
        }
      } else if (data is List) {
        rawList = data;
      }
      return rawList.whereType<Map<String, dynamic>>().toList();
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>> reviewVisitorRequest(
    int id,
    String decision, {
    String? remarks,
  }) async {
    final res = await _dio.put(
      ApiConstants.guardReviewVisitor(id),
      data: {
        'decision': decision,
        if (remarks != null && remarks.trim().isNotEmpty)
          'guard_remarks': remarks.trim(),
      },
    );
    return res.data as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getResidentsList() async {
    try {
      final res = await _dio.get(ApiConstants.guardResidents);
      final data = res.data;
      final List rawList = (data is Map && data['residents'] is List)
          ? data['residents'] as List
          : const [];
      return rawList.whereType<Map<String, dynamic>>().toList();
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>> createWalkinVisitor(
      Map<String, dynamic> payload) async {
    final res = await _dio.post(
      ApiConstants.guardCreateWalkin,
      data: payload,
    );
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> verifyVisitorQr(
    String qrCode, {
    bool openGate = true,
  }) async {
    final res = await _dio.post(
      ApiConstants.guardVerifyQr,
      data: {
        'qr_code': qrCode.trim(),
        'open_gate': openGate,
      },
    );
    return res.data as Map<String, dynamic>;
  }
}

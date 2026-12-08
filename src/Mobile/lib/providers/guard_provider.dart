import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/dio_client.dart';
import '../models/gate_log_model.dart';
import '../services/guard_service.dart';

final guardServiceProvider = Provider<GuardService>((ref) {
  final dio = ref.watch(dioProvider);
  return GuardService(dio);
});

final guardRemoteHistoryProvider =
    FutureProvider<List<GateLogModel>>((ref) async {
  final service = ref.watch(guardServiceProvider);
  return service.getRemoteHistory();
});

final guardVisitorRequestsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final service = ref.watch(guardServiceProvider);
  return service.getGuardVisitorRequests();
});

final guardResidentsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final service = ref.watch(guardServiceProvider);
  return service.getResidentsList();
});

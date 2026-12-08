import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class ApiConstants {
  ApiConstants._(); // prevent instantiation

  static String get domain {
    final raw = dotenv.maybeGet('API_URL');
    if (raw != null && raw.isNotEmpty && !raw.contains('youripadress')) {
      return raw;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080';
    }
    return 'http://127.0.0.1:8080';
  }
  static String get baseUrl => '$domain/api';
  static String get storageUrl => '$domain/storage';

  // Authenticaton
  static const String login = '/auth/login';
  static const String residentLogin = '/auth/resident/login';
  static const String logout = '/auth/logout';
  static const String user = '/auth/me';
  static const String updateProfile = '/auth/profile';
  static const String residentRegister = '/auth/resident/register';
  static const String securityGuardRegister = '/auth/security-guard/register';
  static const String forgotPassword = '/auth/forgot-password';

  // Resident Endpoints
  static const String gateStatus = '/gate/status';
  static const String myGateLogs = '/gate-log/my-logs';
  static const String notifications = '/notification';
  static const String markAllNotificationsRead = '/notification/read-all';
  static String markNotificationRead(int id) => '/notification/$id/read';
  static const String clearAllNotifications = '/notification/clear-all';
  static String deleteNotification(int id) => '/notification/$id';
  static const String myUpdateRequests = '/update-request/my-requests';
  static const String submitUpdateRequest = '/update-request/submit';
  static const String myVehicles = '/resident/vehicles';
  static const String addVehicle = '/resident/vehicle';
  static const String deviceToken = '/device-token';
  static const String announcements = '/announcements';

  // Guard-Only Mobile Remote & Visitor Endpoints
  static const String guardRemoteGate = '/gate/guard-remote';
  static const String guardRemoteHistory = '/gate/guard-remote/history';
  static const String guardVisitorRequests = '/visitor/guard-requests';
  static const String guardResidents = '/visitor/residents';
  static const String guardCreateWalkin = '/visitor/guard-create';
  static const String guardVerifyQr = '/visitor/verify-qr';
  static String guardReviewVisitor(int id) => '/visitor/guard-review/$id';

  // Visitor Request Endpoints (Resident)
  static const String myVisitorRequests = '/visitor/my-requests';
  static const String createVisitorRequest = '/visitor/resident-create';
  static String residentRespond(int id) => '/visitor/resident-respond/$id';
  static String residentCancel(int id) => '/visitor/resident-cancel/$id';
  static String residentExtend(int id) => '/visitor/resident-extend/$id';
  static String residentDelete(int id) => '/visitor/resident-delete/$id';

  // User Endpoints
  static const String users = '/users';
  static String userShow(String slug) => '/users/$slug';
  static String userUpdate(int id) => '/users/$id';
  static String userDelete(int id) => '/users/$id';
  static String userRestore(int id) => '/users/$id/restore';

  // timeouts
  static const Duration connectTimeout = Duration(seconds: 30);
  static const Duration receiveTimeout = Duration(seconds: 30);
}

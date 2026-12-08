import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'services/push_notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables from .env asset
  await dotenv.load(fileName: '.env');

  // Initialize Firebase Cloud Messaging & Android heads-up notification channel
  await PushNotificationService.instance.initialize();

  runApp(
    const ProviderScope(
      child: App(),
    ),
  );
}

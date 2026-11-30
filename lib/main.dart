import 'package:flutter/material.dart';

import 'app/app.dart';
import 'features/auth/services/auth_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await defaultAuthService.initialize();
  } catch (_) {
    // WelcomePage reports storage/network validation failures with a retry.
  }
  runApp(const GreenLoopApp());
}

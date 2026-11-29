import 'package:flutter/material.dart';

import '../../auth/data/auth_models.dart';
import '../../auth/services/auth_service.dart';
import '../../home/presentation/role_navigation_page.dart';

/// Compatibility entry point. Admins use the same role navigation shell
/// regardless of which part of the app opens their home page.
class AdminNavigationPage extends StatelessWidget {
  const AdminNavigationPage({this.authService, super.key});

  final AuthService? authService;

  @override
  Widget build(BuildContext context) =>
      RoleNavigationPage(role: UserRole.admin, authService: authService);
}

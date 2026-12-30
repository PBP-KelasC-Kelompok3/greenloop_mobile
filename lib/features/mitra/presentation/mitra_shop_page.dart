import 'package:flutter/material.dart';

import '../../auth/services/auth_service.dart';
import '../../consumer/presentation/consumer_shop_pages.dart';

/// Mitra uses the shared catalog UI and keeps the mitra checkout flow.
class MitraShopPage extends StatelessWidget {
  const MitraShopPage({this.authService, super.key});

  final AuthService? authService;

  @override
  Widget build(BuildContext context) =>
      ConsumerCatalogPage(authService: authService, mitraCheckout: true);
}

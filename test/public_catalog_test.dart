import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/features/auth/presentation/auth_pages.dart';
import 'package:greenloop_mobile/features/auth/services/auth_service.dart';
import 'package:greenloop_mobile/shared/theme/greenloop_theme.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late List<String> paths;

  // Font uji bawaan jauh lebih lebar daripada Poppins, jadi muat font aslinya.
  setUpAll(() async {
    final loader = FontLoader(GreenLoopTypography.fontFamily);
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      loader.addFont(rootBundle.load('assets/fonts/Poppins-$weight.ttf'));
    }
    await loader.load();
  });

  Future<void> openCatalog(
    WidgetTester tester, {
    Size size = const Size(360, 740),
    String button = 'Lihat Katalog',
  }) async {
    paths = [];
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = MockClient((request) async {
      paths.add(request.url.path);
      if (request.url.path == '/katalog/api/products/') {
        return http.Response(
          jsonEncode({
            'products': [
              {
                'id': 1,
                'name': 'Sabun Batang Natural',
                'category': 'Sabun Batang',
                'description': 'Sabun dari eco-enzyme.',
                'price': 10000,
                'stock': 20,
                'weight_grams': 100,
              },
            ],
            'is_mitra': false,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response(
        '{"detail": "Masuk dulu."}',
        403,
        headers: {'content-type': 'application/json'},
      );
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: GreenLoopTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: GreenLoopMobileTextScaler(TextScaler.noScaling),
          ),
          child: child!,
        ),
        home: WelcomePage(
          authService: AuthService(apiClient: ApiClient(client: client)),
          skipSessionCheck: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final target = find.textContaining(button);
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('tamu melihat produk tanpa memanggil API yang butuh akun', (
    tester,
  ) async {
    await openCatalog(tester);

    expect(find.text('Sabun Batang Natural'), findsOneWidget);
    expect(find.textContaining('sedang dibangun'), findsNothing);

    await tester.tap(find.text('Sabun Batang Natural'));
    await tester.pumpAndSettle();
    expect(find.text('Sabun dari eco-enzyme.'), findsOneWidget);
    expect(find.text('Ulasan pembeli'), findsNothing);
    expect(paths, isNot(contains('/katalog/api/cart/')));
    expect(paths, isNot(contains('/katalog/api/reviews/')));

    await tester.tap(find.text('Masuk untuk Membeli'));
    await tester.pumpAndSettle();
    expect(find.text('Masuk dulu, yuk'), findsOneWidget);
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
  });

  testWidgets('keranjang, favorit, dan tambah meminta tamu masuk', (
    tester,
  ) async {
    await openCatalog(tester);

    for (final target in [
      find.byTooltip('Keranjang (0)'),
      find.byTooltip('Tambah ke favorit'),
      find.text('Favorit'),
      find.byIcon(Icons.add),
    ]) {
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(find.text('Masuk dulu, yuk'), findsOneWidget);
      await tester.tapAt(const Offset(200, 20));
      await tester.pumpAndSettle();
      expect(find.text('Masuk dulu, yuk'), findsNothing);
    }

    await tester.tap(find.byTooltip('Keranjang (0)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Daftar Akun'));
    await tester.pumpAndSettle();
    expect(find.byType(RegisterPage), findsOneWidget);
  });

  testWidgets('tombol Belanja Produk di layar lebar membuka katalog', (
    tester,
  ) async {
    await openCatalog(
      tester,
      size: const Size(1280, 900),
      button: 'Belanja Produk',
    );
    expect(find.text('Sabun Batang Natural'), findsOneWidget);
  });
}

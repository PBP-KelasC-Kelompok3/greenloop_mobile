import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/widgets/gl_components.dart';
import 'package:greenloop_mobile/features/mitra/presentation/mitra_pickup_history_page.dart';
import 'package:greenloop_mobile/dashboard_mitra_page.dart';
import 'package:greenloop_mobile/features/auth/data/auth_models.dart';
import 'package:greenloop_mobile/features/courier/presentation/courier_page.dart';
import 'package:greenloop_mobile/features/home/presentation/demo_login.dart';
import 'package:greenloop_mobile/features/home/presentation/role_navigation_page.dart';
import 'package:greenloop_mobile/features/mitra/presentation/mitra_pickup_page.dart';
import 'package:greenloop_mobile/shared/dummy/dummy_data.dart';
import 'package:greenloop_mobile/shared/theme/greenloop_theme.dart';

void main() {
  testWidgets('tiap role memakai tab bar sesuai Figma', (tester) async {
    const expected = {
      UserRole.mitra: GLTabRole.mitra,
      UserRole.consumer: GLTabRole.konsumen,
      UserRole.courier: GLTabRole.kurir,
      UserRole.admin: GLTabRole.admin,
    };

    for (final entry in expected.entries) {
      await tester.pumpWidget(MaterialApp(
        theme: GreenLoopTheme.light,
        home: RoleNavigationPage(role: entry.key),
      ));

      final tabBar = tester.widget<GLTabBar>(find.byType(GLTabBar));
      expect(tabBar.role, entry.value);
    }
  });

  testWidgets('tab Kurir membuka dashboard kurir dari main', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: GreenLoopTheme.light,
      home: const RoleNavigationPage(role: UserRole.courier),
    ));

    expect(find.byType(CourierDashboardPage), findsOneWidget);

    await tester.tap(find.text('Rute'));
    // Courier screens include a repeating floating animation.
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(CourierDashboardPage), findsOneWidget);
    expect(find.byType(ModulePlaceholderPage), findsNothing);
  });

  testWidgets('masuk demo membuka shell role yang dipilih', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: GreenLoopTheme.light,
      home: const Scaffold(body: Center(child: DemoLoginButton())),
    ));

    await tester.tap(find.text('Masuk demo (tanpa backend)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kurir'));
    // The selected courier dashboard has a repeating animation, so wait for
    // the route transition without waiting for all animations to stop.
    for (var frame = 0;
        frame < 15 && find.byType(RoleNavigationPage).evaluate().isEmpty;
        frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    final shell = find.byType(RoleNavigationPage);
    expect(shell, findsOneWidget);
    final page = tester.widget<RoleNavigationPage>(shell);
    expect(page.role, UserRole.courier);
  });

  testWidgets('tombol Kembali Android dari Jemput ke Beranda, bukan keluar', (
    tester,
  ) async {
    final exits = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') exits.add(call.method);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(MaterialApp(
      theme: GreenLoopTheme.light,
      home: const RoleNavigationPage(role: UserRole.mitra),
    ));
    tester
        .widget<GLTabBar>(find.byType(GLTabBar))
        .onTap(glTabsByRole[GLTabRole.mitra]!
            .indexWhere((tab) => tab.label == 'Jemput'));
    await tester.pump();
    expect(find.byType(MitraPickupPage), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(MitraPickupPage), findsNothing);
    expect(tester.widget<GLTabBar>(find.byType(GLTabBar)).currentIndex, 0);
    expect(exits, isEmpty);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(exits, hasLength(1));
  });

  testWidgets('tab bar Mitra tetap tampil di Jemput dan Riwayat', (
    tester,
  ) async {
    await tester.pumpWidget(MaterialApp(
      theme: GreenLoopTheme.light,
      home: const RoleNavigationPage(role: UserRole.mitra),
    ));
    GLTabBar tabBar() => tester.widget<GLTabBar>(find.byType(GLTabBar));
    final jemput = glTabsByRole[GLTabRole.mitra]!
        .indexWhere((tab) => tab.label == 'Jemput');

    tabBar().onTap(jemput);
    await tester.pump();
    expect(find.byType(MitraPickupPage), findsOneWidget);
    expect(tabBar().currentIndex, jemput);
    // Form dan tombol kirimnya berhenti tepat di atas tab bar.
    expect(
      tester.getBottomLeft(find.byType(MitraPickupPage)).dy,
      tester.getTopLeft(find.byType(GLTabBar)).dy,
    );

    tabBar().onTap(0);
    await tester.pump();
    tester
        .widget<DashboardMitraPage>(find.byType(DashboardMitraPage))
        .onShowHistory!();
    await tester.pump();
    expect(find.byType(MitraPickupHistoryPage), findsOneWidget);

    tabBar().onTap(jemput);
    await tester.pump();
    expect(find.byType(MitraPickupHistoryPage), findsNothing);
    expect(find.byType(MitraPickupPage), findsOneWidget);
  });

  test('format angka dummy', () {
    expect(formatRupiah(32000), 'Rp32.000');
    expect(formatThousands(2430), '2.430');
    expect(formatKg(35.2), '35,2 kg');
    expect(formatKg(40), '40 kg');
  });
}

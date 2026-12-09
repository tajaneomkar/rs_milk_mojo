import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rs_milk_mojo/injection/service_locator.dart';
import 'package:rs_milk_mojo/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      '10. Core screens fit without overflow at phone, tablet, and desktop widths',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await configureDependencies(forceLocalForTest: true);

    Future<void> pumpAtSize(Size size) async {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(const DairyLedgerApp());
      await tester.pumpAndSettle();
    }

    // 1) Phone width (390x844): Auth screen + enter Demo Farm
    await pumpAtSize(const Size(390, 844));
    expect(find.text('Dairy Ledger'), findsWidgets);
    expect(find.text('Explore Demo Farm'), findsWidgets);
    expect(tester.takeException(), isNull);

    // Enter Demo Farm
    await tester.tap(find.widgetWithText(OutlinedButton, 'Explore Demo Farm'));
    await tester.pumpAndSettle();

    // Dashboard visible with bottom navigation on phone
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text("Today's Milk Produced"), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Navigate tabs on phone: Milk -> Customers -> Billing -> More
    await tester.tap(find.text('Milk'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Customers'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Billing'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 2) Tablet portrait (820x1180) & landscape (1180x820): NavigationRail
    await pumpAtSize(const Size(820, 1180));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(tester.takeException(), isNull);

    await pumpAtSize(const Size(1180, 820));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 3) Desktop width (1366x800): Extended NavigationRail + Master-Detail
    await pumpAtSize(const Size(1366, 800));
    expect(find.byType(NavigationRail), findsOneWidget);
    await tester.tap(find.text('Customers'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Billing'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.binding.setSurfaceSize(null);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rs_milk_mojo/injection/service_locator.dart';
import 'package:rs_milk_mojo/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'App switches to Marathi and opens Send Bill on WhatsApp preview sheet',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await configureDependencies(forceLocalForTest: true);
    await tester.binding.setSurfaceSize(const Size(412, 915));

    await tester.pumpWidget(const DairyLedgerApp());
    await tester.pumpAndSettle();

    // Switch language to Marathi on Auth screen
    await tester.tap(find.text('मराठी'));
    await tester.pumpAndSettle();
    expect(find.text('डेमो फार्म पहा'), findsWidgets);

    // Switch back to English and enter Demo Farm
    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Explore Demo Farm'));
    await tester.pumpAndSettle();

    // Navigate to Billing and open Send Bill on WhatsApp for a finalized invoice
    await tester.tap(find.text('Billing'));
    await tester.pumpAndSettle();

    // Switch to Previous Month so finalized invoices appear
    await tester.tap(find.text('Previous Month'));
    await tester.pumpAndSettle();

    final waButtons = find.text('Send Bill on WhatsApp');
    expect(waButtons, findsWidgets);
    await tester.tap(waButtons.first);
    await tester.pumpAndSettle();

    expect(find.text('Live Amount Payable:'), findsOneWidget);
    expect(find.text('Open WhatsApp'), findsOneWidget);
    expect(find.text('Share / Download PDF'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.binding.setSurfaceSize(null);
  });
}

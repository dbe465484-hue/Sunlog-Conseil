// Test de base pour l'application Sunlog Conseil
//
// Pour interagir avec un widget dans le test, utilisez l'utilitaire WidgetTester
// du package flutter_test.

import 'package:flutter_test/flutter_test.dart';

import 'package:sunlog_app/main.dart';

void main() {
  testWidgets('Sunlog App Test - Écran de chargement', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const SunlogApp());

    // Verify that the loading screen is displayed
    expect(find.text('Chargement...'), findsOneWidget);
  });
}

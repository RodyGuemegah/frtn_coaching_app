import 'package:flutter/material.dart';
import 'package:flutter_application_app/models/app_user.dart';
import 'package:flutter_application_app/screens/profile_edit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const lucas = AppUser(
    uid: 'lucas',
    email: 'lucas@test.fr',
    displayName: 'Lucas Martin',
    age: 24,
    heightCm: 178,
    weightKg: 72.5,
    goal: 'Prise de masse',
  );

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: ProfileEditScreen(user: lucas)));
  }

  bool? enabled(WidgetTester tester, String value) =>
      tester.widget<TextField>(find.ancestor(of: find.text(value), matching: find.byType(TextField))).enabled;

  testWidgets('pré-remplit le profil ; email et objectif en lecture seule', (tester) async {
    await pump(tester);
    // Ancien profil sans prénom/nom séparés : le nom affiché est découpé.
    expect(find.text('Lucas'), findsOneWidget);
    expect(find.text('Martin'), findsOneWidget);
    expect(find.text('24'), findsOneWidget);
    expect(find.text('178'), findsOneWidget);
    expect(find.text('72,5'), findsOneWidget, reason: 'virgule décimale');
    expect(enabled(tester, 'lucas@test.fr'), isFalse);
    expect(enabled(tester, 'Prise de masse'), isFalse);
  });

  testWidgets('bloque l\'enregistrement si le prénom est vide ou une valeur hors bornes', (tester) async {
    await pump(tester);
    await tester.enterText(find.text('Lucas'), '');
    await tester.enterText(find.text('178'), '300');
    await tester.tap(find.text('ENREGISTRER'));
    await tester.pump();
    expect(find.text('Requis'), findsOneWidget);
    expect(find.text('Entre 100 et 250 cm'), findsOneWidget);
  });
}

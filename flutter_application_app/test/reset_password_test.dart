import 'package:flutter/material.dart';
import 'package:flutter_application_app/screens/reset_password.dart';
import 'package:flutter_application_app/services/auth_service.dart';
import 'package:flutter_application_app/utils/password_rules.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuth extends AuthService {
  final bool validLink;
  String? savedPassword;
  String? signedInWith;
  _FakeAuth({this.validLink = true});

  @override
  Future<String> verifyResetCode(String code) async {
    if (!validLink) throw const PasswordLinkException('Ce lien a expiré.');
    return 'lucas@test.fr';
  }

  @override
  Future<String?> confirmReset(String code, String newPassword) async {
    savedPassword = newPassword;
    return null;
  }

  @override
  Future<String?> signIn(String email, String password) async {
    signedInWith = '$email:$password';
    return null;
  }
}

void main() {
  group('règles du mot de passe', () {
    test('valide seulement 8+ caractères avec lettre et chiffre', () {
      expect(isPasswordValid('abc12'), isFalse);
      expect(isPasswordValid('abcdefgh'), isFalse);
      expect(isPasswordValid('12345678'), isFalse);
      expect(isPasswordValid('musculation1'), isTrue);
    });

    test('force', () {
      expect(passwordStrength(''), 0);
      expect(passwordStrength('abc1'), 1);
      expect(passwordStrength('abcdefg1'), 2);
      expect(passwordStrength('abcdefg1!'), 3);
      expect(passwordStrength('abcdefghijk1'), 3);
    });

    test('lien Firebase', () {
      expect(PasswordResetLink.fromUri(Uri.parse('https://x.app/?mode=resetPassword&oobCode=ABC'))?.code, 'ABC');
      expect(PasswordResetLink.fromUri(Uri.parse('https://x.app/?mode=verifyEmail&oobCode=ABC')), isNull);
      expect(PasswordResetLink.fromUri(Uri.parse('https://x.app/')), isNull);
    });
  });

  Future<void> pump(WidgetTester tester, _FakeAuth auth, VoidCallback onDone) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: ResetPasswordScreen(code: 'c', auth: auth, onDone: onDone)));
    await tester.pumpAndSettle();
  }

  testWidgets('enregistre le mot de passe puis connecte l\'élève', (tester) async {
    final auth = _FakeAuth();
    var done = false;
    await pump(tester, auth, () => done = true);
    expect(find.textContaining('lucas@test.fr', findRichText: true), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'court1');
    await tester.enterText(fields.at(1), 'court1');
    await tester.tap(find.text('ENREGISTRER'));
    await tester.pumpAndSettle();
    expect(auth.savedPassword, isNull, reason: 'règles non respectées');

    await tester.enterText(fields.at(0), 'musculation1');
    await tester.enterText(fields.at(1), 'musculation2');
    await tester.tap(find.text('ENREGISTRER'));
    await tester.pumpAndSettle();
    expect(find.text('Les deux mots de passe sont différents'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(1), 'musculation1');
    await tester.tap(find.text('ENREGISTRER'));
    await tester.pumpAndSettle();
    expect(auth.savedPassword, 'musculation1');
    expect(auth.signedInWith, 'lucas@test.fr:musculation1');
    expect(find.text('C\'EST TOUT BON'), findsOneWidget);

    await tester.tap(find.text('ACCÉDER À MON ESPACE'));
    expect(done, isTrue);
  });

  testWidgets('lien expiré : message et retour à la connexion', (tester) async {
    var done = false;
    await pump(tester, _FakeAuth(validLink: false), () => done = true);
    expect(find.text('LIEN EXPIRÉ'), findsOneWidget);
    expect(find.text('Ce lien a expiré.'), findsOneWidget);
    await tester.tap(find.text('Retour à la connexion'));
    expect(done, isTrue);
  });
}

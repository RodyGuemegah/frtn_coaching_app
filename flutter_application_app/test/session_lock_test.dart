import 'package:flutter_application_app/models/app_user.dart';
import 'package:flutter_application_app/utils/session_lock.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  AppUser eleve({String? session}) => AppUser.fromDoc('lucas', {
        'email': 'l@t.fr',
        'displayName': 'Lucas Martin',
        'role': 'eleve',
        'activeSessionId': ?session,
      });

  test('lit la session active du profil', () {
    expect(eleve(session: 'abc').activeSessionId, 'abc');
    expect(eleve().activeSessionId, isNull);
  });

  test('un autre appareil a pris la main → déconnexion', () {
    expect(isSessionTakenOver(eleve(session: 'autre'), 'moi'), isTrue);
  });

  test('ma propre session, ou la mienne pas encore enregistrée → on reste connecté', () {
    expect(isSessionTakenOver(eleve(session: 'moi'), 'moi'), isFalse);
    expect(isSessionTakenOver(eleve(session: 'autre'), null), isFalse, reason: 'session en cours d\'enregistrement');
    expect(isSessionTakenOver(eleve(), 'moi'), isFalse, reason: 'aucune session déclarée');
  });

  test('le coach peut être connecté sur plusieurs appareils', () {
    final coach = AppUser.fromDoc('coach', {'email': 'c@t.fr', 'displayName': 'Rodney', 'role': 'coach', 'activeSessionId': 'autre'});
    expect(isSessionTakenOver(coach, 'moi'), isFalse);
  });

  test('identifiants de session aléatoires de 32 caractères hexadécimaux', () {
    final a = newSessionId(), b = newSessionId();
    expect(a, matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(a, isNot(b));
  });
}

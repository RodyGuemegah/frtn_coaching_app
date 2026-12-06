import 'package:flutter_application_app/models/app_user.dart';
import 'package:flutter_application_app/utils/session_lock.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  AppUser eleve({int? active}) => AppUser.fromDoc('lucas', {
        'email': 'l@t.fr',
        'displayName': 'Lucas Martin',
        'role': 'eleve',
        'sessionAuthTime': ?active,
      });

  test('lit la session active du profil', () {
    expect(eleve(active: 1000).sessionAuthTime, 1000);
    expect(eleve().sessionAuthTime, isNull);
  });

  test('aucune session ou session plus ancienne → cet appareil s\'inscrit', () {
    expect(checkSession(eleve(), 1000), SessionCheck.claim);
    expect(checkSession(eleve(active: 900), 1000), SessionCheck.claim);
  });

  test('ma propre session → on reste connecté', () {
    expect(checkSession(eleve(active: 1000), 1000), SessionCheck.ok);
  });

  test('un appareil connecté plus tard a pris la main → déconnexion', () {
    expect(checkSession(eleve(active: 1200), 1000), SessionCheck.takenOver);
  });

  test('le coach peut être connecté sur plusieurs appareils', () {
    final coach = AppUser.fromDoc('coach', {'email': 'c@t.fr', 'displayName': 'Rodney', 'role': 'coach', 'sessionAuthTime': 1200});
    expect(checkSession(coach, 1000), SessionCheck.ok);
  });
}

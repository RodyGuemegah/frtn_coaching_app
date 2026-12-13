import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:frtn_coaching/models/app_user.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('un profil sans champ archived est actif', () {
    final u = AppUser.fromDoc('lucas', {'email': 'l@t.fr', 'displayName': 'Lucas Martin', 'role': 'eleve'});
    expect(u.archived, isFalse);
    expect(u.archivedAt, isNull);
  });

  test('lit archived et archivedAt', () {
    final u = AppUser.fromDoc('emma', {
      'email': 'e@t.fr',
      'displayName': 'Emma Bertrand',
      'archived': true,
      'archivedAt': Timestamp.fromDate(DateTime(2026, 10, 14)),
    });
    expect(u.archived, isTrue);
    expect(u.archivedAt, DateTime(2026, 10, 14));
  });

  test("archived n'est jamais écrit par toMap (géré par setArchived)", () {
    const u = AppUser(uid: 'x', email: 'x@t.fr', displayName: 'X', archived: true);
    expect(u.toMap().containsKey('archived'), isFalse);
  });

  test('profil coach créé à la main sans email ni nom : complété par le compte de connexion', () {
    final bare = AppUser.fromDoc('c', {'role': 'coach'});
    expect(bare.initials, '?');
    final fixed = bare.withAuthFallback(email: 'rudy@gmail.com', displayName: null);
    expect(fixed.initials, 'R');
    expect(fixed.isCoach, isTrue);
    expect(fixed.nameOrEmail, 'rudy@gmail.com');
    final complete = AppUser.fromDoc('c', {'role': 'coach', 'email': 'a@b.fr', 'firstName': 'Rudy', 'lastName': 'Florestan', 'displayName': 'Rudy Florestan'});
    expect(identical(complete.withAuthFallback(email: 'x@y.fr'), complete), isTrue);
  });
}

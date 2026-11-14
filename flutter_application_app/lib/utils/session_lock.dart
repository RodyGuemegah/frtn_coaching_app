import 'dart:math';

import '../models/app_user.dart';

/// Un seul appareil connecté à la fois par compte élève : chaque appareil
/// déclare un identifiant de session dans `users/{uid}.activeSessionId` ;
/// le dernier connecté gagne, les autres se déconnectent. Le coach n'est
/// pas concerné (il peut utiliser son Mac et son téléphone en même temps).

const otherDeviceMessage = 'Tu as été déconnecté car ton compte a été ouvert sur un autre appareil.';

/// Cet appareil doit-il se déconnecter ? [mySessionId] est `null` tant que
/// l'appareil n'a pas encore enregistré sa propre session.
bool isSessionTakenOver(AppUser profile, String? mySessionId) =>
    !profile.isCoach &&
    mySessionId != null &&
    profile.activeSessionId != null &&
    profile.activeSessionId != mySessionId;

/// Identifiant aléatoire (128 bits) d'une session d'appareil.
String newSessionId() {
  final r = Random.secure();
  return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}

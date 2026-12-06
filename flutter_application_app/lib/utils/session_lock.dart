import '../models/app_user.dart';

/// Un seul appareil connecté à la fois par compte élève.
///
/// Chaque connexion Firebase a une heure (`auth_time` du jeton, en secondes),
/// impossible à falsifier. L'appareil le plus récemment connecté l'inscrit dans
/// `users/{uid}.sessionAuthTime` ; les règles Firestore refusent ensuite les
/// données à tout jeton plus ancien, et l'app déconnecte l'appareil évincé.
/// Le dernier à SE CONNECTER gagne (rouvrir l'app ne suffit pas). Le coach
/// n'est pas concerné.

const otherDeviceMessage = 'Tu as été déconnecté car ton compte a été ouvert sur un autre appareil.';

enum SessionCheck {
  /// Cet appareil est le plus récent : il doit s'inscrire comme session active.
  claim,

  /// Cet appareil est la session active (ou le compte n'est pas concerné).
  ok,

  /// Un appareil connecté plus tard a pris la main : se déconnecter.
  takenOver,
}

/// [myAuthTime] : `auth_time` (secondes) du jeton de cet appareil.
SessionCheck checkSession(AppUser profile, int myAuthTime) {
  if (profile.isCoach) return SessionCheck.ok;
  final active = profile.sessionAuthTime;
  if (active == null || active < myAuthTime) return SessionCheck.claim;
  if (active > myAuthTime) return SessionCheck.takenOver;
  return SessionCheck.ok;
}

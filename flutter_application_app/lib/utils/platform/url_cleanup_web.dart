import 'package:web/web.dart' as web;

/// Retire `?mode=…&oobCode=…` de la barre d'adresse (le lien est à usage unique :
/// un rechargement ne doit pas rouvrir l'écran de mot de passe).
void clearUrlQuery() {
  final loc = web.window.location;
  web.window.history.replaceState(null, '', '${loc.pathname}${loc.hash}');
}

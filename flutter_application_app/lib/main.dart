import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'firebase_options.dart';
import 'models/app_user.dart';
import 'screens/coach/coach_home.dart';
import 'screens/home.dart';
import 'screens/login.dart';
import 'screens/reset_password.dart';
import 'services/auth_service.dart';
import 'services/user_service.dart';
import 'theme/app_colors.dart';
import 'theme/app_text.dart';
import 'theme/app_theme.dart';
import 'utils/errors.dart';
import 'utils/password_rules.dart';
import 'utils/platform/url_cleanup.dart';
import 'utils/session_lock.dart';
import 'widgets/cartes.dart';
import 'widgets/current_user_scope.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  /// Web : lien « Choisir mon mot de passe » reçu par email (`?mode=resetPassword&oobCode=…`).
  PasswordResetLink? _resetLink = kIsWeb ? PasswordResetLink.fromUri(Uri.base) : null;

  @override
  Widget build(BuildContext context) {
    final link = _resetLink;
    if (link == null) return const AuthGate();
    return _App(
      key: const ValueKey('reset-password'),
      home: ResetPasswordScreen(
        code: link.code,
        onDone: () {
          clearUrlQuery();
          setState(() => _resetLink = null);
        },
      ),
    );
  }
}

/// MaterialApp de l'application. Il est construit SOUS le profil connecté
/// (`CurrentUserScope`) pour que toutes les routes poussées et tous les
/// dialogues y aient accès. La [key] change à chaque connexion / déconnexion,
/// ce qui repart d'une pile de navigation vide.
class _App extends StatelessWidget {
  final Widget home;
  const _App({super.key, required this.home});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FRTN Coaching',
      debugShowCheckedModeBanner: false,
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: buildAppTheme(),
      home: home,
    );
  }
}

/// Étape 1 : état d'authentification Firebase → Login ou RoleGate.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  Stream<User?> _auth = AuthService().authStateChanges;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _auth,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _App(
            key: const ValueKey('auth-error'),
            home: _FullScreenMessage(
              message: friendlyErrorMessage(snapshot.error!),
              action: GhostButton(
                label: 'Réessayer',
                onPressed: () => setState(() => _auth = AuthService().authStateChanges),
              ),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _App(key: ValueKey('splash'), home: _Splash());
        }
        final user = snapshot.data;
        if (user == null) return const _App(key: ValueKey('login'), home: LoginScreen());
        return RoleGate(key: ValueKey(user.uid), user: user);
      },
    );
  }
}

/// Étape 2 : profil Firestore (`users/{uid}`) → espace coach ou espace élève.
/// Sans document (compte historique), l'utilisateur est traité comme élève.
class RoleGate extends StatefulWidget {
  final User user;
  const RoleGate({super.key, required this.user});

  @override
  State<RoleGate> createState() => _RoleGateState();
}

class _RoleGateState extends State<RoleGate> {
  late final Stream<AppUser?> _profile = UserService().watchUser(widget.user.uid);

  /// Heure de connexion de CET appareil (`auth_time` du jeton, en secondes).
  int? _authTime;
  bool _claiming = false;
  bool _signingOut = false;

  @override
  void initState() {
    super.initState();
    widget.user.getIdTokenResult().then((t) {
      final at = t.authTime;
      if (at != null && mounted) setState(() => _authTime = at.millisecondsSinceEpoch ~/ 1000);
    }, onError: (Object _) {});
  }

  /// Un seul appareil à la fois : l'appareil connecté le plus récemment
  /// s'inscrit comme session active ; les autres se déconnectent (et les règles
  /// Firestore leur refusent déjà les données).
  void _enforceSingleDevice(AppUser profile) {
    final authTime = _authTime;
    if (authTime == null || profile.archived || _signingOut) return;
    switch (checkSession(profile, authTime)) {
      case SessionCheck.ok:
        break;
      case SessionCheck.claim:
        if (_claiming) return;
        _claiming = true;
        // Hors ligne / refusé : on réessaiera au prochain changement du profil.
        UserService().claimSession(profile.uid, authTime).whenComplete(() => _claiming = false).ignore();
      case SessionCheck.takenOver:
        _signingOut = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => AuthService().signOutWithReason(otherDeviceMessage));
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppUser?>(
      stream: _profile,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _App(
            key: const ValueKey('profile-error'),
            home: _FullScreenMessage(
              message: friendlyErrorMessage(snapshot.error!),
              action: GhostButton(label: 'Se déconnecter', onPressed: () => AuthService().signOut()),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _App(key: ValueKey('splash'), home: _Splash());
        }
        // Sans document (compte historique), rien à verrouiller.
        if (snapshot.data != null) _enforceSingleDevice(snapshot.data!);
        final profile = snapshot.data?.withAuthFallback(
              email: widget.user.email,
              displayName: widget.user.displayName,
            ) ??
            AppUser.fallback(
              uid: widget.user.uid,
              email: widget.user.email,
              displayName: widget.user.displayName,
            );
        // Élève retiré par son coach : accès suspendu (son historique est conservé).
        if (!profile.isCoach && profile.archived) {
          return _App(
            key: ValueKey('${profile.uid}-archived'),
            home: _SuspendedScreen(coachName: profile.coachName),
          );
        }
        // La clé inclut le rôle : passer élève ↔ coach repart d'une navigation vide,
        // mais une simple mise à jour du profil (nom, poids…) garde la pile ouverte.
        return CurrentUserScope(
          user: profile,
          child: _App(
            key: ValueKey('${profile.uid}-${profile.role.key}'),
            home: profile.isCoach ? const CoachShell() : const HomeScreen(),
          ),
        );
      },
    );
  }
}

/// Écran de chargement (connexion / profil en cours de vérification).
/// Reprend l'écran de démarrage natif à l'identique — même fond, logo centré
/// à la même taille — pour que le passage de l'un à l'autre soit invisible.
class _Splash extends StatelessWidget {
  const _Splash();

  /// Largeur du logo sur l'écran natif : splash_logo.png (720 px) est traité
  /// par flutter_native_splash comme une image @4x → 180 points.
  static const _logoWidth = 180.0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Center(
            child: Image.asset(
              'assets/images/logo_frtn.webp',
              width: _logoWidth,
              filterQuality: FilterQuality.medium,
              semanticLabel: 'FRTN Coaching',
            ),
          ),
          // Indicateur discret en bas : il ne décale pas le logo.
          const Positioned(
            left: 0,
            right: 0,
            bottom: 72,
            child: Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.accent),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FullScreenMessage extends StatelessWidget {
  final String message;
  final Widget action;
  const _FullScreenMessage({required this.message, required this.action});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ErrorCard(message: message),
                const SizedBox(height: 16),
                action,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Écran affiché à un élève retiré par son coach.
class _SuspendedScreen extends StatelessWidget {
  final String? coachName;
  const _SuspendedScreen({this.coachName});

  @override
  Widget build(BuildContext context) {
    final coach = (coachName?.trim().isNotEmpty ?? false) ? coachName!.trim() : 'ton coach';
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 76,
                    height: 76,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.card2),
                    child: const Icon(Icons.pause_rounded, color: AppColors.muted, size: 40),
                  ),
                ),
                const SizedBox(height: 20),
                Text(AppText.upper('Accès suspendu'), textAlign: TextAlign.center, style: AppText.screenTitle),
                const SizedBox(height: 10),
                Text(
                  'Ton accompagnement avec $coach est en pause. '
                  'Contacte-le pour réactiver ton compte : tout ton historique est conservé.',
                  textAlign: TextAlign.center,
                  style: AppText.bodyText.copyWith(color: AppColors.muted),
                ),
                const SizedBox(height: 28),
                GhostButton(label: 'Se déconnecter', onPressed: () => AuthService().signOut()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

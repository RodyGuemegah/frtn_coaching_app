import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../utils/password_rules.dart';
import '../widgets/brand_background.dart';
import '../widgets/cartes.dart';

enum _Step { checking, invalid, form, done }

/// Page ouverte par le lien de l'email « Choisir mon mot de passe »
/// (nouvel élève ou mot de passe oublié). Remplace la page générique de Firebase.
///
/// [onDone] est appelé pour rejoindre l'app (connecté si tout s'est bien passé).
class ResetPasswordScreen extends StatefulWidget {
  final String code;
  final VoidCallback onDone;
  final AuthService? auth;

  const ResetPasswordScreen({super.key, required this.code, required this.onDone, this.auth});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  late final AuthService _auth = widget.auth ?? AuthService();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  _Step _step = _Step.checking;
  String? _email;
  String? _error;
  bool _saving = false;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _password.addListener(() => setState(() {}));
    _check();
  }

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    setState(() {
      _step = _Step.checking;
      _error = null;
    });
    try {
      final email = await _auth.verifyResetCode(widget.code);
      if (mounted) setState(() => (_email = email, _step = _Step.form));
    } on PasswordLinkException catch (e) {
      if (mounted) setState(() => (_error = e.message, _step = _Step.invalid));
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await _auth.confirmReset(widget.code, _password.text);
    if (error == null && _email != null) {
      // Connexion directe : l'élève n'a pas à retaper ce qu'il vient de choisir.
      await _auth.signIn(_email!, _password.text);
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = error;
      if (error == null) _step = _Step.done;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: BrandBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 16),
                        Center(
                          child: Image.asset(
                            'assets/images/logo_frtn.webp',
                            height: 150,
                            filterQuality: FilterQuality.medium,
                            semanticLabel: 'FRTN Coaching',
                          ),
                        ),
                        const SizedBox(height: 18),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 280),
                          switchInCurve: Curves.easeOutCubic,
                          transitionBuilder: (child, anim) => FadeTransition(
                            opacity: anim,
                            child: SlideTransition(
                              position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(anim),
                              child: child,
                            ),
                          ),
                          child: KeyedSubtree(key: ValueKey(_step), child: _body()),
                        ),
                        const SizedBox(height: 28),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() => switch (_step) {
        _Step.checking => const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.accent),
              ),
            ),
          ),
        _Step.invalid => _message(
            icon: Icons.link_off_rounded,
            gradient: false,
            title: 'Lien expiré',
            text: _error ?? 'Ce lien n\'est plus valide.',
            button: GhostButton(label: 'Retour à la connexion', onPressed: widget.onDone),
          ),
        _Step.form => _form(),
        _Step.done => _message(
            icon: Icons.check_rounded,
            gradient: true,
            title: 'C\'est tout bon',
            text: 'Ton mot de passe est enregistré. Utilise-le désormais pour te connecter à FRTN Coaching.',
            button: PrimaryButton(label: 'Accéder à mon espace', onPressed: widget.onDone),
          ),
      };

  Widget _form() {
    final pwd = _password.text;
    final strength = passwordStrength(pwd);
    return _Panel(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(AppText.upper('Ton mot de passe'), style: AppText.screenTitle),
            const SizedBox(height: 6),
            Text.rich(
              TextSpan(
                style: AppText.caption.copyWith(fontSize: 13),
                children: [
                  const TextSpan(text: 'Choisis le mot de passe du compte '),
                  TextSpan(
                    text: _email ?? '',
                    style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            TextFormField(
              controller: _password,
              obscureText: _obscure,
              autofillHints: const [AutofillHints.newPassword],
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Nouveau mot de passe',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'Afficher' : 'Masquer',
                  icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              validator: (v) => isPasswordValid(v ?? '') ? null : 'Le mot de passe ne respecte pas les règles',
            ),
            const SizedBox(height: 12),
            _StrengthBar(strength: strength, visible: pwd.isNotEmpty),
            const SizedBox(height: 12),
            for (final rule in passwordRules) _RuleRow(label: rule.label, ok: rule.test(pwd)),
            const SizedBox(height: 14),
            TextFormField(
              controller: _confirm,
              obscureText: _obscure,
              autofillHints: const [AutofillHints.newPassword],
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Confirme le mot de passe',
                prefixIcon: Icon(Icons.verified_user_outlined),
              ),
              validator: (v) => v == _password.text ? null : 'Les deux mots de passe sont différents',
              onFieldSubmitted: (_) => _save(),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              child: _error == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(padding: const EdgeInsets.only(top: 14), child: ErrorCard(message: _error!)),
            ),
            const SizedBox(height: 22),
            PrimaryButton(label: 'Enregistrer', loading: _saving, onPressed: _save),
          ],
        ),
      ),
    );
  }

  Widget _message({
    required IconData icon,
    required bool gradient,
    required String title,
    required String text,
    required Widget button,
  }) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: gradient ? AppColors.accentGradient : null,
                color: gradient ? null : AppColors.card2,
                boxShadow: gradient
                    ? [BoxShadow(color: AppColors.accent.withValues(alpha: 0.35), blurRadius: 28)]
                    : null,
              ),
              child: Icon(icon, color: gradient ? Colors.white : AppColors.muted, size: 38),
            ),
          ),
          const SizedBox(height: 18),
          Text(AppText.upper(title), textAlign: TextAlign.center, style: AppText.screenTitle),
          const SizedBox(height: 8),
          Text(text, textAlign: TextAlign.center, style: AppText.bodyText.copyWith(color: AppColors.muted)),
          const SizedBox(height: 24),
          button,
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  final Widget child;
  const _Panel({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: child,
    );
  }
}

/// Jauge de force en 3 segments.
class _StrengthBar extends StatelessWidget {
  final int strength;
  final bool visible;
  const _StrengthBar({required this.strength, required this.visible});

  @override
  Widget build(BuildContext context) {
    final color = switch (strength) {
      0 || 1 => AppColors.accent,
      2 => const Color(0xFFF2A33A),
      _ => const Color(0xFF3DDC84),
    };
    return Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              height: 5,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                color: visible && i < (strength == 0 ? 1 : strength) ? color : AppColors.card2,
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
        SizedBox(
          width: 78,
          child: Text(
            visible ? passwordStrengthLabel(strength) : '',
            textAlign: TextAlign.right,
            style: AppText.caption.copyWith(color: visible ? color : AppColors.muted, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _RuleRow extends StatelessWidget {
  final String label;
  final bool ok;
  const _RuleRow({required this.label, required this.ok});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: Icon(
              ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
              key: ValueKey(ok),
              size: 16,
              color: ok ? const Color(0xFF3DDC84) : AppColors.muted,
            ),
          ),
          const SizedBox(width: 8),
          Text(label, style: AppText.caption.copyWith(color: ok ? AppColors.text : AppColors.muted)),
        ],
      ),
    );
  }
}

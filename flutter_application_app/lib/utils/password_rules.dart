/// Règles d'un nouveau mot de passe élève, affichées en direct sous le champ.
class PasswordRule {
  final String label;
  final bool Function(String) test;
  const PasswordRule(this.label, this.test);
}

const passwordMinLength = 8;

final passwordRules = <PasswordRule>[
  PasswordRule('$passwordMinLength caractères minimum', (p) => p.length >= passwordMinLength),
  PasswordRule('Au moins une lettre', (p) => RegExp(r'[A-Za-zÀ-ÿ]').hasMatch(p)),
  PasswordRule('Au moins un chiffre', (p) => RegExp(r'\d').hasMatch(p)),
];

bool isPasswordValid(String p) => passwordRules.every((r) => r.test(p));

/// Force de 0 à 3 : nombre de règles respectées, +1 bonus (plafonné) si le mot
/// de passe est long (12+) ou contient un symbole.
int passwordStrength(String p) {
  if (p.isEmpty) return 0;
  final met = passwordRules.where((r) => r.test(p)).length;
  if (met < passwordRules.length) return met >= 2 ? 1 : 0;
  final bonus = p.length >= 12 || RegExp(r'[^A-Za-zÀ-ÿ0-9]').hasMatch(p);
  return bonus ? 3 : 2;
}

String passwordStrengthLabel(int s) => switch (s) {
      0 || 1 => 'Trop faible',
      2 => 'Correct',
      _ => 'Solide',
    };

/// Lien d'action Firebase (« Choisir mon mot de passe » reçu par email).
/// `null` si l'URL n'en est pas un.
class PasswordResetLink {
  final String code;
  const PasswordResetLink(this.code);

  static PasswordResetLink? fromUri(Uri uri) {
    final q = uri.queryParameters;
    final code = q['oobCode'];
    if (q['mode'] != 'resetPassword' || code == null || code.isEmpty) return null;
    return PasswordResetLink(code);
  }
}

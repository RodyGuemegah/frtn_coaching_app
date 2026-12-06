import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Fond des écrans hors connexion (login, mot de passe) : noir + halos rouges.
class BrandBackground extends StatelessWidget {
  final Widget child;
  const BrandBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(top: -80, right: -60, child: _glow(AppColors.accent.withValues(alpha: 0.35), 220)),
        Positioned(bottom: -100, left: -80, child: _glow(AppColors.accentDark.withValues(alpha: 0.25), 260)),
        child,
      ],
    );
  }

  static Widget _glow(Color color, double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
        ),
      );
}

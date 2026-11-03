import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/app_user.dart';
import '../services/user_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../utils/errors.dart';
import '../utils/validators.dart';
import '../widgets/cartes.dart';
import '../widgets/feedback.dart';

/// « Modifier mon profil » (élève) : identité et données physiques.
/// L'email (adresse de connexion) et l'objectif (fixé par le coach) sont en lecture seule.
class ProfileEditScreen extends StatefulWidget {
  final AppUser user;
  const ProfileEditScreen({super.key, required this.user});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _firstName = TextEditingController(text: widget.user.firstName);
  late final _lastName = TextEditingController(text: widget.user.lastName);
  late final _age = TextEditingController(text: widget.user.age?.toString() ?? '');
  late final _height = TextEditingController(text: widget.user.heightCm?.toString() ?? '');
  late final _weight = TextEditingController(
    text: widget.user.weightKg == null ? '' : widget.user.weightKg.toString().replaceAll('.', ','),
  );
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final u = widget.user;
    // Anciens profils sans prénom/nom séparés : on découpe le nom affiché.
    if (u.firstName.isEmpty && u.lastName.isEmpty && u.displayName.trim().isNotEmpty) {
      final parts = u.displayName.trim().split(RegExp(r'\s+'));
      _firstName.text = parts.first;
      _lastName.text = parts.skip(1).join(' ');
    }
  }

  @override
  void dispose() {
    for (final c in [_firstName, _lastName, _age, _height, _weight]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await UserService().updateMyProfile(
        widget.user.uid,
        firstName: _firstName.text,
        lastName: _lastName.text,
        age: int.tryParse(_age.text.trim()),
        heightCm: int.tryParse(_height.text.trim()),
        weightKg: parseUserNumber(_weight.text),
      );
      if (!mounted) return;
      showToast(context, 'Profil mis à jour');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final goal = widget.user.goal;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.accent,
        title: Text(AppText.upper('Mon profil')),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            Row(
              children: [
                Expanded(child: _field('Prénom *', _firstName, validator: _required, capitalization: TextCapitalization.words)),
                const SizedBox(width: 12),
                Expanded(child: _field('Nom *', _lastName, validator: _required, capitalization: TextCapitalization.words)),
              ],
            ),
            _readOnly('Email (adresse de connexion)', widget.user.email),
            const SectionLabel('Mes informations'),
            Row(
              children: [
                Expanded(
                  child: _field('Âge', _age,
                      keyboard: TextInputType.number,
                      validator: ageValidator,
                      formatters: intInput(),
                      hint: '${ProfileLimits.minAge}–${ProfileLimits.maxAge}'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _field('Taille (cm)', _height,
                      keyboard: TextInputType.number,
                      validator: heightValidator,
                      formatters: intInput(),
                      hint: '${ProfileLimits.minHeightCm}–${ProfileLimits.maxHeightCm}'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _field('Poids (kg)', _weight,
                      keyboard: const TextInputType.numberWithOptions(decimal: true),
                      validator: weightValidator,
                      formatters: decimalInput(),
                      hint: '${ProfileLimits.minWeightKg}–${ProfileLimits.maxWeightKg}'),
                ),
              ],
            ),
            _readOnly('Objectif du programme (fixé par ton coach)', goal ?? 'Pas encore défini'),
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

  Widget _field(
    String label,
    TextEditingController controller, {
    TextInputType? keyboard,
    String? Function(String?)? validator,
    TextCapitalization capitalization = TextCapitalization.none,
    List<TextInputFormatter>? formatters,
    String? hint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(label),
        TextFormField(
          controller: controller,
          keyboardType: keyboard,
          textCapitalization: capitalization,
          validator: validator,
          inputFormatters: formatters,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          style: const TextStyle(color: AppColors.text),
          decoration: InputDecoration(hintText: hint, errorMaxLines: 2),
        ),
      ],
    );
  }

  Widget _readOnly(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(label),
        TextFormField(
          initialValue: value,
          enabled: false,
          style: const TextStyle(color: AppColors.muted),
          decoration: const InputDecoration(
            suffixIcon: Icon(Icons.lock_outline_rounded, size: 18, color: AppColors.muted),
          ),
        ),
      ],
    );
  }

  static String? _required(String? v) => (v == null || v.trim().isEmpty) ? 'Requis' : null;
}

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Text(text, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
    );
  }
}

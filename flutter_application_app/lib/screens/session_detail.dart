import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../models/session_model.dart';
import '../models/session_template.dart';
import '../services/session_service.dart';
import '../services/template_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../utils/errors.dart';
import '../utils/session_stats.dart';
import '../utils/format.dart';
import '../widgets/cartes.dart';
import '../widgets/current_user_scope.dart';
import '../widgets/feedback.dart';
import '../widgets/ressenti_sheet.dart';
import '../widgets/tags.dart';
import 'coach/coach_create_session.dart';
import 'chat_screen.dart';

/// Détail d'une séance. Côté élève : permet de la marquer comme faite avec un
/// ressenti. Côté coach (`readOnly`) : consultation, et — si [student] est
/// fourni — modification / suppression via le menu ⋮.
class SessionDetailScreen extends StatefulWidget {
  final String uid;
  final SessionModel session;
  final bool readOnly;

  /// Élève propriétaire de la séance, fourni uniquement côté coach :
  /// active les actions Modifier / Supprimer.
  final AppUser? student;

  const SessionDetailScreen({
    super.key,
    required this.uid,
    required this.session,
    this.readOnly = false,
    this.student,
  });

  @override
  State<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends State<SessionDetailScreen> {
  late final Stream<SessionModel?> _stream = SessionService().watchSession(widget.uid, widget.session.id);
  bool _saving = false;

  /// Dernière version reçue de Firestore (pour éditer la séance à jour).
  late SessionModel? _latest = widget.session;

  bool get _canManage => widget.student != null;

  void _edit() {
    final s = _latest;
    if (s == null) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => CoachCreateSessionScreen(students: [widget.student!], initial: s),
    ));
  }

  /// « Dupliquer » : nouvelle séance au même contenu, une semaine plus tard,
  /// pour le même élève ou un autre (choix dans le formulaire).
  void _duplicate() {
    final s = _latest;
    if (s == null) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => CoachCreateSessionScreen(prefill: s),
    ));
  }

  /// « Enregistrer comme modèle » : copie le contenu de la séance dans la
  /// bibliothèque de modèles du coach, sous un nom choisi.
  Future<void> _saveAsTemplate() async {
    final s = _latest;
    if (s == null) return;
    final name = await _askTemplateName(s.title);
    if (name == null || !mounted) return;
    final coach = CurrentUserScope.of(context);
    final template = SessionTemplate.fromSession(s);
    try {
      await TemplateService().createTemplate(
        coach.uid,
        SessionTemplate(
          id: '',
          title: name,
          durationMin: template.durationMin,
          coachNote: template.coachNote,
          exercises: template.exercises,
        ),
      );
      if (mounted) showToast(context, 'Modèle « $name » enregistré');
    } catch (e) {
      if (mounted) showToast(context, friendlyErrorMessage(e), type: ToastType.error);
    }
  }

  Future<String?> _askTemplateName(String initial) {
    // Pas de dispose() manuel : le dialogue l'utilise encore pendant son
    // animation de fermeture ; il est libéré avec le dialogue.
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppText.upper('Nouveau modèle')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Le contenu de la séance (exercices, durée, consigne) sera réutilisable pour tous tes élèves.',
              style: AppText.caption,
            ),
            const SizedBox(height: 14),
            TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nom du modèle'),
              onSubmitted: (v) {
                if (v.trim().isNotEmpty) Navigator.pop(ctx, v.trim());
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler', style: TextStyle(color: AppColors.muted)),
          ),
          TextButton(
            onPressed: () {
              final v = controller.text.trim();
              if (v.isNotEmpty) Navigator.pop(ctx, v);
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }

  Future<void> _delete() async {
    final s = _latest;
    if (s == null) return;
    final ok = await showConfirmDialog(
      context,
      title: 'Supprimer la séance ?',
      message: s.isDone
          ? '« ${s.title} » est déjà faite. Son ressenti sera perdu et elle disparaîtra de l\'historique de ${widget.student!.shortName}.'
          : '« ${s.title} » (${sessionDateTag(s.date)}) disparaîtra du programme de ${widget.student!.shortName}.',
      confirmLabel: 'Supprimer',
    );
    if (!ok || !mounted) return;
    try {
      await SessionService().deleteSession(widget.uid, s.id);
      if (!mounted) return;
      showToast(context, 'Séance « ${s.title} » supprimée');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showToast(context, friendlyErrorMessage(e), type: ToastType.error);
    }
  }

  Future<void> _markDone(SessionModel session) async {
    final feedback = await showRessentiSheet(context);
    if (feedback == null || !mounted) return;
    setState(() => _saving = true);
    try {
      await SessionService().markDone(widget.uid, session.id, feedback);
      if (!mounted) return;
      await showSuccessSheet(
        context,
        title: 'Séance terminée',
        message: 'Bravo ! Ton ressenti « ${feedback.ressenti.label} » a été envoyé à ton coach.',
        emoji: '💪',
        buttonLabel: 'Bien joué',
      );
    } catch (e) {
      if (mounted) showToast(context, friendlyErrorMessage(e), type: ToastType.error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.accent,
        title: Text(AppText.upper('Séance')),
        actions: [
          if (_canManage)
            PopupMenuButton<String>(
              color: AppColors.panel,
              icon: const Icon(Icons.more_vert),
              onSelected: (v) => switch (v) {
                'edit' => _edit(),
                'duplicate' => _duplicate(),
                'template' => _saveAsTemplate(),
                _ => _delete(),
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'edit',
                  child: Row(children: [Icon(Icons.edit_outlined, size: 18), SizedBox(width: 10), Text('Modifier')]),
                ),
                PopupMenuItem(
                  value: 'duplicate',
                  child: Row(children: [Icon(Icons.copy_all_outlined, size: 18), SizedBox(width: 10), Text('Dupliquer')]),
                ),
                PopupMenuItem(
                  value: 'template',
                  child: Row(children: [
                    Icon(Icons.bookmark_add_outlined, size: 18),
                    SizedBox(width: 10),
                    Text('Enregistrer comme modèle'),
                  ]),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Row(children: [
                    Icon(Icons.delete_outline, size: 18, color: AppColors.accent),
                    SizedBox(width: 10),
                    Text('Supprimer', style: TextStyle(color: AppColors.accent)),
                  ]),
                ),
              ],
            ),
        ],
      ),
      body: StreamBuilder<SessionModel?>(
        stream: _stream,
        initialData: widget.session,
        builder: (context, snapshot) {
          // En cas d'erreur réseau / droits, StreamBuilder perd la donnée :
          // on conserve la dernière version connue au lieu d'afficher « supprimée ».
          if (!snapshot.hasError) _latest = snapshot.data;
          final session = _latest;
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
            children: [
              if (snapshot.hasError) ...[
                ErrorCard(message: friendlyErrorMessage(snapshot.error!)),
                const SizedBox(height: 12),
              ],
              if (session == null)
                const AppCard(child: Text('Cette séance a été supprimée.', style: TextStyle(color: AppColors.muted)))
              else
                ..._buildSession(context, session),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _buildSession(BuildContext context, SessionModel s) {
    final coach = s.coachName?.trim().isNotEmpty == true ? s.coachName!.trim() : 'ton coach';
    final duration = s.durationMin != null ? ' · ~${s.durationMin} min' : '';
    final missed = isMissed(s, DateTime.now());
    return [
      Align(
        alignment: Alignment.centerLeft,
        child: TagChip(
          missed ? 'Manquée · ${formatDate(s.date)} · ${formatTime(s.date)}' : sessionDateTag(s.date),
          style: s.isDone || missed ? TagStyle.neutral : TagStyle.today,
        ),
      ),
      const SizedBox(height: 8),
      Text(AppText.upper(s.title), style: AppText.heroTitle.copyWith(fontSize: 26)),
      const SizedBox(height: 4),
      Text('Assignée par $coach$duration', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
      if (s.coachNote != null) ...[
        const SizedBox(height: 14),
        AppCard(
          decoration: BoxDecoration(
            color: AppColors.panel,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: RichText(
            text: TextSpan(
              style: const TextStyle(color: AppColors.muted, fontSize: 13, height: 1.4),
              children: [
                const TextSpan(text: '📝 '),
                const TextSpan(text: 'Consigne du coach : ', style: TextStyle(color: AppColors.text, fontWeight: FontWeight.w700)),
                TextSpan(text: s.coachNote),
              ],
            ),
          ),
        ),
      ],
      const SectionLabel('Exercices'),
      if (s.exercises.isEmpty)
        const AppCard(child: Text('Aucun exercice renseigné.', style: TextStyle(color: AppColors.muted)))
      else
        for (int i = 0; i < s.exercises.length; i++)
          ExerciseRow(index: i + 1, name: s.exercises[i].name, detail: s.exercises[i].label),
      const SizedBox(height: 12),
      if (s.isDone) _DoneCard(session: s)
      else if (!widget.readOnly) ...[
        if (missed) ...[
          const NoticeCard(
            'Cette séance était prévue un jour passé. Tu l\'as faite en décalé ? Tu peux encore la valider.',
            icon: Icons.event_busy_outlined,
          ),
          const SizedBox(height: 10),
        ],
        PrimaryButton(label: '✓ Marquer la séance comme faite', loading: _saving, onPressed: () => _markDone(s)),
      ],
      if (!widget.readOnly && CurrentUserScope.of(context).coachId != null) ...[
        const SizedBox(height: 10),
        GhostButton(
          label: '💬 Envoyer un message au coach',
          onPressed: () {
            final me = CurrentUserScope.of(context);
            Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ChatScreen(
                student: me,
                coachUid: me.coachId!,
                coachName: me.coachName,
                sessionId: s.id,
                sessionTitle: s.title,
              ),
            ));
          },
        ),
      ],
    ];
  }
}

class _DoneCard extends StatelessWidget {
  final SessionModel session;
  const _DoneCard({required this.session});

  @override
  Widget build(BuildContext context) {
    final fb = session.feedback;
    return AppCard(
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: AppColors.accent, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Séance faite', style: TextStyle(color: AppColors.text, fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              if (fb != null)
                TagChip(
                  session.feedbackValidated ? 'Retour validé' : 'En attente du coach',
                  style: session.feedbackValidated ? TagStyle.active : TagStyle.neutral,
                ),
            ],
          ),
          if (fb != null) ...[
            const SizedBox(height: 10),
            Text('Ressenti : ${fb.ressenti.emoji} ${fb.ressenti.label}',
                style: const TextStyle(color: AppColors.text, fontSize: 13)),
            if (fb.comment != null) ...[
              const SizedBox(height: 4),
              Text('« ${fb.comment} »', style: const TextStyle(color: AppColors.muted, fontSize: 13, fontStyle: FontStyle.italic)),
            ],
          ],
          if (session.doneAt != null) ...[
            const SizedBox(height: 6),
            Text('Le ${formatDayLong(session.doneAt!)}', style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
          ],
        ],
      ),
    );
  }
}

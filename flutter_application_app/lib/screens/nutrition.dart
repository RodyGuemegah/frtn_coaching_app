import 'package:flutter/material.dart';
import '../models/meal_model.dart';
import '../services/meal_service.dart';
import '../theme/app_colors.dart';
import '../utils/errors.dart';
import '../utils/format.dart';
import '../utils/session_stats.dart';
import '../widgets/cartes.dart';
import '../widgets/feedback.dart';
import '../widgets/meal_widgets.dart';
import '../widgets/week_strip.dart';
import '../theme/app_text.dart';

class NutritionScreen extends StatefulWidget {
  final String uid;
  const NutritionScreen({super.key, required this.uid});

  @override
  State<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends State<NutritionScreen> {
  DateTime _day = startOfDay(DateTime.now());
  late DateTime _weekStart = startOfWeek(_day);
  late Stream<List<MealModel>> _weekStream = _watchWeek(_weekStart);

  Stream<List<MealModel>> _watchWeek(DateTime monday) =>
      MealService().watchMealsBetween(widget.uid, monday, addDays(monday, 7));

  void _selectDay(DateTime d) {
    final day = startOfDay(d);
    final monday = startOfWeek(day);
    setState(() {
      _day = day;
      // On ne recrée l'écoute Firestore que si l'on change de semaine.
      if (monday != _weekStart) {
        _weekStart = monday;
        _weekStream = _watchWeek(monday);
      }
    });
  }

  Future<void> _toggle(MealModel m) async {
    // On ne coche pas un repas d'un jour à venir.
    if (_day.isAfter(startOfDay(DateTime.now()))) {
      showToast(context, 'Tu pourras cocher ce repas le jour J', type: ToastType.info);
      return;
    }
    try {
      await MealService().toggleEaten(widget.uid, m.id, !m.eaten);
    } catch (e) {
      if (!mounted) return;
      showToast(context, friendlyErrorMessage(e), type: ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<MealModel>>(
      stream: _weekStream,
      builder: (context, snapshot) {
        final now = DateTime.now();
        final week = snapshot.data ?? const <MealModel>[];
        final meals = week.where((m) => isSameDay(m.date, _day)).toList();
        final markedDays = week.map((m) => startOfDay(m.date)).toSet();
        final totalKcal = meals.fold<int>(0, (sum, m) => sum + m.kcal);
        final eatenKcal = meals.where((m) => m.eaten).fold<int>(0, (sum, m) => sum + m.kcal);
        final totalProt = meals.fold<int>(0, (sum, m) => sum + m.protein);
        final dayLabel = relativeDayLabel(_day, now);
        final isToday = isSameDay(_day, now);

        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            ScreenTitle(
              'Programme alimentaire',
              subtitle: meals.isEmpty ? 'Tes repas planifiés apparaîtront ici' : 'Objectif : $totalKcal kcal · $totalProt g protéines',
            ),
            const SizedBox(height: 12),
            WeekStrip(selected: _day, onSelect: _selectDay, marked: markedDays),
            if (!isToday)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _selectDay(now),
                  icon: const Icon(Icons.today_outlined, size: 16),
                  label: const Text("Revenir à aujourd'hui"),
                  style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                ),
              )
            else
              const SizedBox(height: 14),
            if (snapshot.hasError)
              ErrorCard(message: friendlyErrorMessage(snapshot.error!))
            else if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData)
              const Padding(padding: EdgeInsets.symmetric(vertical: 32), child: Center(child: CircularProgressIndicator()))
            else ...[
              _SummaryCard(label: dayLabel, eatenKcal: eatenKcal, totalKcal: totalKcal),
              SectionLabel(isToday ? 'Repas du jour' : 'Repas · ${formatDayLong(_day)}'),
              if (meals.isEmpty)
                AppCard(
                  child: Text(
                    isToday ? "Aucun repas programmé pour aujourd'hui." : 'Aucun repas programmé ce jour-là.',
                    style: const TextStyle(color: AppColors.muted),
                  ),
                )
              else
                for (final m in meals) _MealRow(meal: m, onTap: () => _toggle(m)),
            ],
          ],
        );
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String label;
  final int eatenKcal, totalKcal;
  const _SummaryCard({required this.label, required this.eatenKcal, required this.totalKcal});

  @override
  Widget build(BuildContext context) {
    final ratio = totalKcal == 0 ? 0.0 : (eatenKcal / totalKcal).clamp(0.0, 1.0);
    return AppCard(
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                const SizedBox(height: 2),
                Text('$eatenKcal / $totalKcal kcal', style: AppText.number.copyWith(color: AppColors.text)),
              ],
            ),
          ),
          SizedBox(
            width: 56,
            height: 56,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: ratio,
                  strokeWidth: 6,
                  backgroundColor: AppColors.card2,
                  color: AppColors.accent,
                ),
                Text('${(ratio * 100).round()}%',
                    style: const TextStyle(color: AppColors.text, fontSize: 11, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MealRow extends StatelessWidget {
  final MealModel meal;
  final VoidCallback onTap;
  const _MealRow({required this.meal, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final m = meal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(mealEmoji(m.title), style: const TextStyle(fontSize: 24)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m.time.isEmpty ? m.title : '${m.title} · ${m.time}',
                          style: const TextStyle(color: AppColors.text, fontSize: 15, fontWeight: FontWeight.w700)),
                      if (m.description != null) ...[
                        const SizedBox(height: 2),
                        Text(m.description!, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  m.eaten ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: m.eaten ? AppColors.accent : AppColors.muted,
                ),
              ],
            ),
            const SizedBox(height: 10),
            MacroChips.ofMeal(m),
          ],
        ),
      ),
    );
  }
}

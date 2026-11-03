import '../models/session_model.dart';
import 'format.dart';

/// Calculs purs (testables sans Firebase) sur une liste de séances.

DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

/// Lundi 00:00 de la semaine de [d].
DateTime startOfWeek(DateTime d) => addDays(startOfDay(d), -(d.weekday - 1));

/// Prochaine séance non faite, à partir d'aujourd'hui (les séances manquées du passé sont ignorées).
SessionModel? nextSession(List<SessionModel> sessions, DateTime now) {
  final today = startOfDay(now);
  final upcoming = sessions.where((s) => !s.isDone && !s.date.isBefore(today)).toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  return upcoming.isEmpty ? null : upcoming.first;
}

/// Séances de la semaine courante (lundi 00:00 inclus → lundi suivant exclu).
({int done, int total}) weekCount(List<SessionModel> sessions, DateTime now) {
  final start = startOfWeek(now);
  final end = addDays(start, 7);
  final week = sessions.where((s) => !s.date.isBefore(start) && s.date.isBefore(end)).toList();
  return (done: week.where((s) => s.isDone).length, total: week.length);
}

/// Assiduité du mois courant sur les séances déjà passées : faites / passées, en %.
/// `null` s'il n'y a aucune séance passée ce mois-ci.
int? monthAttendancePct(List<SessionModel> sessions, DateTime now) {
  final monthStart = DateTime(now.year, now.month);
  final past = sessions.where((s) => !s.date.isBefore(monthStart) && s.date.isBefore(now)).toList();
  if (past.isEmpty) return null;
  return (past.where((s) => s.isDone).length * 100 / past.length).round();
}

/// Séance manquée : non faite et prévue AVANT aujourd'hui. Une séance du jour
/// dont l'heure est passée reste « à venir » : l'élève peut encore la faire.
bool isMissed(SessionModel s, DateTime now) => !s.isDone && s.date.isBefore(startOfDay(now));

/// Répartit les séances : à venir (plus proche d'abord), manquées et terminées
/// (plus récentes d'abord).
({List<SessionModel> upcoming, List<SessionModel> missed, List<SessionModel> done}) splitSessions(
  List<SessionModel> sessions,
  DateTime now,
) {
  final upcoming = sessions.where((s) => !s.isDone && !isMissed(s, now)).toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  final missed = sessions.where((s) => isMissed(s, now)).toList()..sort((a, b) => b.date.compareTo(a.date));
  final done = sessions.where((s) => s.isDone).toList()..sort((a, b) => b.date.compareTo(a.date));
  return (upcoming: upcoming, missed: missed, done: done);
}

int totalDone(List<SessionModel> sessions) => sessions.where((s) => s.isDone).length;

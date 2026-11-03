import 'package:flutter_application_app/models/session_model.dart';
import 'package:flutter_application_app/utils/format.dart';
import 'package:flutter_application_app/utils/session_stats.dart';
import 'package:flutter_test/flutter_test.dart';

SessionModel _s(String id, DateTime date, {bool done = false}) => SessionModel(
  id: id,
  title: id,
  status: done ? 'done' : 'todo',
  date: date,
  exercises: const [],
);

void main() {
  // Mercredi 16 septembre 2026, 10h00.
  final now = DateTime(2026, 9, 16, 10);

  group('nextSession', () {
    test('ignore les séances manquées du passé', () {
      final list = [_s('hier', DateTime(2026, 9, 15, 18)), _s('demain', DateTime(2026, 9, 17, 18))];
      expect(nextSession(list, now)?.id, 'demain');
    });

    test("inclut une séance d'aujourd'hui même si l'heure est passée", () {
      final list = [_s('ce-matin', DateTime(2026, 9, 16, 7)), _s('demain', DateTime(2026, 9, 17, 18))];
      expect(nextSession(list, now)?.id, 'ce-matin');
    });

    test('saute les séances déjà faites', () {
      final list = [_s('faite', DateTime(2026, 9, 17), done: true), _s('todo', DateTime(2026, 9, 18))];
      expect(nextSession(list, now)?.id, 'todo');
    });

    test('null sans séance à venir', () {
      expect(nextSession([_s('hier', DateTime(2026, 9, 15))], now), isNull);
    });
  });

  group('weekCount', () {
    test('inclut lundi 00:00 et exclut le lundi suivant', () {
      final list = [
        _s('lundi-minuit', DateTime(2026, 9, 14), done: true),
        _s('dimanche', DateTime(2026, 9, 20, 23, 59)),
        _s('lundi-suivant', DateTime(2026, 9, 21)),
        _s('semaine-passee', DateTime(2026, 9, 13, 12), done: true),
      ];
      final r = weekCount(list, now);
      expect(r.total, 2);
      expect(r.done, 1);
    });
  });

  group('monthAttendancePct', () {
    test('null sans séance passée ce mois-ci', () {
      expect(monthAttendancePct([_s('futur', DateTime(2026, 9, 20))], now), isNull);
    });

    test('ratio faites / passées', () {
      final list = [
        _s('a', DateTime(2026, 9, 1), done: true),
        _s('b', DateTime(2026, 9, 3), done: true),
        _s('c', DateTime(2026, 9, 5)),
        _s('d', DateTime(2026, 9, 8), done: true),
        _s('futur', DateTime(2026, 9, 25)),
        _s('mois-dernier', DateTime(2026, 8, 30)),
      ];
      expect(monthAttendancePct(list, now), 75);
    });
  });

  test('totalDone', () {
    expect(totalDone([_s('a', now, done: true), _s('b', now), _s('c', now, done: true)]), 2);
  });

  group("changement d'heure (25/10/2026)", () {
    test('addDays reste sur des jours entiers', () {
      expect(addDays(DateTime(2026, 10, 19), 6), DateTime(2026, 10, 25));
      expect(addDays(DateTime(2026, 10, 19), 7), DateTime(2026, 10, 26));
      expect(addDays(DateTime(2026, 10, 26), -1), DateTime(2026, 10, 25));
    });

    test('startOfWeek du lundi après le changement = lundi 26 à minuit', () {
      expect(startOfWeek(DateTime(2026, 10, 28, 12)), DateTime(2026, 10, 26));
      expect(startOfWeek(DateTime(2026, 10, 25, 22)), DateTime(2026, 10, 19));
    });

    test('weekCount compte bien la séance du dimanche du changement', () {
      final list = [_s('dimanche-25', DateTime(2026, 10, 25, 23, 30))];
      expect(weekCount(list, DateTime(2026, 10, 21)).total, 1);
    });
  });

  group('séances manquées', () {
    test("isMissed : passée et non faite ; une séance du jour n'est jamais manquée", () {
      expect(isMissed(_s('hier', DateTime(2026, 9, 15, 18)), now), isTrue);
      expect(isMissed(_s('ce-matin', DateTime(2026, 9, 16, 7)), now), isFalse);
      expect(isMissed(_s('hier-faite', DateTime(2026, 9, 15, 18), done: true), now), isFalse);
      expect(isMissed(_s('demain', DateTime(2026, 9, 17, 18)), now), isFalse);
    });

    test('splitSessions : 3 groupes triés', () {
      final list = [
        _s('lundi', DateTime(2026, 9, 14, 18)),
        _s('mardi', DateTime(2026, 9, 15, 18)),
        _s('ce-matin', DateTime(2026, 9, 16, 7)),
        _s('vendredi', DateTime(2026, 9, 18, 18)),
        _s('jeudi', DateTime(2026, 9, 17, 18)),
        _s('faite-1', DateTime(2026, 9, 10), done: true),
        _s('faite-2', DateTime(2026, 9, 12), done: true),
      ];
      final r = splitSessions(list, now);
      expect(r.upcoming.map((s) => s.id), ['ce-matin', 'jeudi', 'vendredi']);
      expect(r.missed.map((s) => s.id), ['mardi', 'lundi'], reason: 'la plus récente d\'abord');
      expect(r.done.map((s) => s.id), ['faite-2', 'faite-1']);
    });
  });

  test('relativeDayLabel : aujourd\'hui / demain / hier / jour en toutes lettres', () {
    expect(relativeDayLabel(DateTime(2026, 9, 16, 22), now), "Aujourd'hui");
    expect(relativeDayLabel(DateTime(2026, 9, 17), now), 'Demain');
    expect(relativeDayLabel(DateTime(2026, 9, 15), now), 'Hier');
    expect(relativeDayLabel(DateTime(2026, 9, 18), now), formatDayLong(DateTime(2026, 9, 18)));
    // Passage à l'heure d'hiver (nuit du 24 au 25 octobre 2026).
    expect(relativeDayLabel(DateTime(2026, 10, 26), DateTime(2026, 10, 25, 12)), 'Demain');
  });
}

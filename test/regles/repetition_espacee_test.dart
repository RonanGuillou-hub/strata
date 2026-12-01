// T-08 : intégration de FSRS derrière un point d'accès unique (règles sans écran ni base).
import 'package:flutter_test/flutter_test.dart';
import 'package:fsrs/fsrs.dart' show Rating;
import 'package:strata/regles/repetition_espacee.dart';

final lundi = DateTime.utc(2026, 11, 30, 8);

/// Une carte passée en révision, avec un souvenir solide de quelques jours.
MemoireCarte enRevision(RepetitionEspacee fsrs) {
  var memoire = MemoireCarte.nouvelle;
  var date = lundi;
  for (var i = 0; i < 3; i++) {
    memoire = fsrs.reviser(memoire, Note.bien, le: date);
    date = memoire.dateEcheance!;
  }
  expect(memoire.etat, EtatMemorisation.revision);
  return memoire;
}

void main() {
  final fsrs = RepetitionEspacee(flou: false);

  test('T-08 CA-1 : ★ à ★★★★ donnent « à revoir », « difficile », « bien » et « facile »', () {
    expect([1, 2, 3, 4].map(Note.deEtoiles), [Note.aRevoir, Note.difficile, Note.bien, Note.facile]);
    expect(Note.values.map((note) => note.code), ['a_revoir', 'difficile', 'bien', 'facile']);
  });

  test('T-08 CA-1 : un nombre d’étoiles hors de 1 à 4 est refusé', () {
    expect(() => Note.deEtoiles(0), throwsArgumentError);
    expect(() => Note.deEtoiles(5), throwsArgumentError);
  });

  test('T-08 CA-1 : chaque note arrive à FSRS comme la note correspondante', () {
    expect(Note.values.map((note) => note.versFsrs), [Rating.again, Rating.hard, Rating.good, Rating.easy]);
  });

  test('T-08 CA-2 : un QCM juste donne « bien », un QCM faux « à revoir »', () {
    expect(Note.deQcm(juste: true), Note.bien);
    expect(Note.deQcm(juste: false), Note.aRevoir);
  });

  test('T-08 CA-3 : une carte nouvelle mieux notée revient plus tard', () {
    final echeances = Note.values.map((note) => fsrs.reviser(MemoireCarte.nouvelle, note, le: lundi).dateEcheance!);
    expect(echeances.toList(), orderedEquals(echeances.toList()..sort()));
    expect(echeances.toSet(), hasLength(3), reason: '« à revoir » et « difficile » : demain toutes les deux');
  });

  test('T-08 CA-3 : une carte en révision mieux notée revient plus tard, même avec le flou', () {
    for (final reglage in [fsrs, RepetitionEspacee()]) {
      final memoire = enRevision(reglage);
      final le = memoire.dateEcheance!;
      final intervalles = Note.values.map((note) => reglage.reviser(memoire, note, le: le).intervalle!).toList();
      for (var i = 1; i < intervalles.length; i++) {
        expect(
          intervalles[i],
          greaterThan(intervalles[i - 1]),
          reason: '${Note.values[i]} après ${Note.values[i - 1]}',
        );
      }
    }
  });

  test('T-08 RG-29 : une carte ratée revient le lendemain, en réapprentissage', () {
    final memoire = enRevision(fsrs);
    final ratee = fsrs.reviser(memoire, Note.aRevoir, le: memoire.dateEcheance!);
    expect(ratee.etat, EtatMemorisation.reapprentissage);
    expect(ratee.intervalle, const Duration(days: 1));
    final reprise = fsrs.reviser(ratee, Note.bien, le: ratee.dateEcheance!);
    expect(reprise.etat, EtatMemorisation.revision);
    expect(reprise.intervalle, greaterThan(const Duration(days: 1)));
  });

  group('une séance par jour : pas d’étapes dans la journée (correction du 30/11/2026)', () {
    test('T-08 DT-09 : une carte nouvelle juste revient dans 3 jours, une fausse demain', () {
      Duration apres(Note note) => fsrs.reviser(MemoireCarte.nouvelle, note, le: lundi).intervalle!;
      expect(apres(Note.aRevoir), const Duration(days: 1));
      expect(apres(Note.difficile), const Duration(days: 1));
      expect(apres(Note.bien), const Duration(days: 3));
      expect(apres(Note.facile), greaterThan(const Duration(days: 3)));
    });

    test('T-08 DT-09 : aucune note ne fait revenir une carte le jour même, même avec le flou', () {
      for (final reglage in [fsrs, RepetitionEspacee()]) {
        for (final depart in [MemoireCarte.nouvelle, enRevision(reglage)]) {
          final le = depart.dateEcheance ?? lundi;
          for (final note in Note.values) {
            final apres = reglage.reviser(depart, note, le: le);
            expect(apres.intervalle, greaterThanOrEqualTo(const Duration(days: 1)), reason: '$note');
            expect(apres.etat, isNot(EtatMemorisation.apprentissage));
          }
        }
      }
    });

    test('T-08 DT-09 : une carte restée « en apprentissage » sous l’ancien réglage prend un intervalle en jours', () {
      final ancienne = MemoireCarte(
        etat: EtatMemorisation.apprentissage,
        dateEcheance: lundi.add(const Duration(minutes: 10)),
        dateRevision: lundi,
        stabilite: 2.3,
        difficulte: 2.1,
        etape: 1,
      );
      final apres = fsrs.reviser(ancienne, Note.bien, le: lundi.add(const Duration(days: 1)));
      expect(apres.etat, EtatMemorisation.revision);
      expect(apres.intervalle, greaterThanOrEqualTo(const Duration(days: 2)));
    });
  });

  test('T-08 CA-4 : les dates sont en temps universel, même si la révision est datée en heure locale', () {
    final memoire = fsrs.reviser(MemoireCarte.nouvelle, Note.bien, le: DateTime(2026, 11, 30, 9));
    expect(memoire.dateRevision!.isUtc, isTrue);
    expect(memoire.dateEcheance!.isUtc, isTrue);
    final ligne = memoire.versLigne();
    expect(ligne['date_revision'], endsWith('Z'));
    expect(ligne['date_echeance'], endsWith('Z'));
  });

  test('T-08 CA-4 : l’intervalle est date_echeance − date_revision', () {
    final memoire = enRevision(fsrs);
    expect(memoire.intervalle, memoire.dateEcheance!.difference(memoire.dateRevision!));
    expect(MemoireCarte.nouvelle.intervalle, isNull);
  });

  test('T-08 CA-4 : la mémoire d’une carte se relit telle qu’elle a été enregistrée', () {
    final memoire = enRevision(fsrs);
    final relue = MemoireCarte.deLigne(memoire.versLigne());
    expect(relue, memoire);
    final suite = fsrs.reviser(relue, Note.facile, le: memoire.dateEcheance!);
    expect(suite, fsrs.reviser(memoire, Note.facile, le: memoire.dateEcheance!));
  });

  test('T-08 CA-4 : une carte jamais révisée se lit « nouvelle », sans date ni calcul', () {
    final ligne = {
      'etat_memorisation': 'nouvelle',
      'date_echeance': null,
      'date_revision': null,
      'stabilite': null,
      'difficulte': null,
      'etape': null,
    };
    expect(MemoireCarte.deLigne(ligne), MemoireCarte.nouvelle);
    expect(MemoireCarte.nouvelle.versLigne(), ligne);
  });

  test('T-08 RG-34 : une carte est retenue durablement quand l’intervalle atteint 21 jours', () {
    MemoireCarte avecIntervalle(int jours) => MemoireCarte(
      etat: EtatMemorisation.revision,
      dateRevision: lundi,
      dateEcheance: lundi.add(Duration(days: jours)),
      stabilite: 20,
      difficulte: 5,
    );
    expect(avecIntervalle(20).retenueDurablement, isFalse);
    expect(avecIntervalle(21).retenueDurablement, isTrue);
    expect(MemoireCarte.nouvelle.retenueDurablement, isFalse);
  });

  test('T-08 CA-6 : le plancher repousse une échéance trop proche, et laisse une échéance plus lointaine', () {
    final proche = fsrs.reviser(MemoireCarte.nouvelle, Note.difficile, le: lundi);
    expect(proche.intervalle, const Duration(days: 1));
    final planchee = proche.auPlusTot(lundi.add(plancherCarteJuste));
    expect(planchee.dateEcheance, lundi.add(const Duration(days: 2)));
    expect(
      [planchee.etat, planchee.stabilite, planchee.difficulte],
      [proche.etat, proche.stabilite, proche.difficulte],
    );
    final loin = fsrs.reviser(MemoireCarte.nouvelle, Note.bien, le: lundi);
    expect(loin.auPlusTot(lundi.add(plancherCarteJuste)), loin);
  });
}

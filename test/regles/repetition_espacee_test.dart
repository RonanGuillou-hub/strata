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
    expect(echeances.toSet(), hasLength(4));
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

  test('T-08 RG-29 : une carte ratée revient plus tôt et repasse en réapprentissage', () {
    final memoire = enRevision(fsrs);
    final ratee = fsrs.reviser(memoire, Note.aRevoir, le: memoire.dateEcheance!);
    expect(ratee.etat, EtatMemorisation.reapprentissage);
    expect(ratee.intervalle, lessThan(memoire.intervalle!));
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
}

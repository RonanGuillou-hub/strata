// US-35 : le rappel du matin, côté données (DepotRappel) et textes de la notification. Base en mémoire sur le PC.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/rappel.dart';

import '../aides/cours_revisable.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late int ml;
  var maintenant = DateTime(2026, 12, 2, 20);

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    ml = (await DepotCours(base).creer(nom: 'Machine learning')).id;
    maintenant = DateTime(2026, 12, 2, 20);
  });
  tearDown(() => base.close());

  DepotRappel depot() => DepotRappel(base, horloge: () => maintenant);

  test(
    'US-35 CA-1 : le rappel est désactivé au départ ; l’heure choisie est gardée, et retirée à la désactivation',
    () async {
      expect(await depot().heure(), isNull);
      await depot().regler((heure: 7, minute: 30));
      expect(await depot().heure(), (heure: 7, minute: 30));
      expect((await base.query('parametres')).single['heure_rappel'], '07:30');
      await depot().regler(null);
      expect(await depot().heure(), isNull);
    },
  );

  test('US-35 CA-4 : les rappels prévus des prochains matins, avec le nombre de cartes de chaque cours', () async {
    await creerModuleValide(base, ml, 'Régression');
    final python = (await DepotCours(base).creer(nom: 'Python')).id;
    await creerModuleValide(base, python, 'Bases');
    await depot().regler((heure: 8, minute: 0));
    final prevus = await depot().prevoir();
    expect(prevus.first.quand, DateTime(2026, 12, 3, 8), reason: 'aujourd’hui 8 h est passé : demain matin');
    expect(prevus, hasLength(6), reason: 'sur 7 jours, aujourd’hui compris');
    final r = prevus.first;
    expect(r.parCours, [('Machine learning', 3), ('Python', 3)]);
    expect([r.total, r.aRevoir, r.nouvelles], [6, 0, 6]);
  });

  test('US-35 CA-6 : rien à revoir, pas de rappel ; un cours archivé ne compte pas', () async {
    await depot().regler((heure: 8, minute: 0));
    expect(await depot().prevoir(), isEmpty);
    await creerModuleValide(base, ml, 'Régression');
    await DepotCours(base).archiver(ml);
    expect(await depot().prevoir(), isEmpty);
  });

  test('US-35 CA-6 : la séance du jour déjà terminée, pas de rappel ce matin-là', () async {
    await creerModuleValide(base, ml, 'Régression');
    await depot().regler((heure: 8, minute: 0));
    maintenant = DateTime(2026, 12, 2, 7);
    expect((await depot().prevoir()).first.quand, DateTime(2026, 12, 2, 8));
    final seances = DepotSeances(base, horloge: () => maintenant);
    final id = await seances.commencer(ml, await seances.serieDuJour(ml));
    await seances.terminer(id);
    expect((await depot().prevoir()).first.quand, DateTime(2026, 12, 3, 8));
  });

  test('US-35 CA-4 : le titre et le texte de la notification', () {
    final r = RappelPrevu(
      quand: DateTime(2026, 12, 3, 8),
      parCours: const [('Machine learning', 9), ('Python', 3)],
      aRevoir: 7,
      nouvelles: 5,
      minutes: 6,
    );
    expect(titreRappel(r), '12 cartes à revoir aujourd’hui');
    expect(texteRappel(r), 'Machine learning 9 · Python 3. Environ 6 min.');
    final seul = RappelPrevu(quand: r.quand, parCours: const [('Python', 1)], aRevoir: 1, nouvelles: 0);
    expect(titreRappel(seul), '1 carte à revoir aujourd’hui');
    expect(texteRappel(seul), 'Python 1.', reason: 'sans durée connue, pas d’estimation');
    expect(heureEnClair((heure: 8, minute: 0)), '8 h 00');
    expect(heureEnClair((heure: 7, minute: 5)), '7 h 05');
  });
}

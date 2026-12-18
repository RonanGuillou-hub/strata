// US-95 : le rappel du soir, côté données (DepotRappel, Rappels) et textes de la notification. Base en mémoire sur le
// PC ; les notifications d'Android sont une doublure.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/rappel.dart';

import '../aides/cours_revisable.dart';
import '../aides/notifieur.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late int ml;
  var maintenant = DateTime(2026, 12, 2, 18);

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    ml = (await DepotCours(base).creer(nom: 'Machine learning')).id;
    maintenant = DateTime(2026, 12, 2, 18);
  });
  tearDown(() => base.close());

  DepotRappel depot() => DepotRappel(base, horloge: () => maintenant);
  DepotSeances seances() => DepotSeances(base, horloge: () => maintenant);

  test('US-95 CA-1 : le rappel du soir est réglé à 20 h au départ ; l’heure choisie est gardée, ou retirée', () async {
    expect(await depot().heureSoir(), (heure: 20, minute: 0));
    await depot().reglerSoir((heure: 21, minute: 30));
    expect(await depot().heureSoir(), (heure: 21, minute: 30));
    expect((await base.query('parametres')).single['heure_rappel_soir'], '21:30');
    await depot().reglerSoir(null);
    expect(await depot().heureSoir(), isNull);
  });

  test('US-95 CA-2 : ce soir, les cartes de la série du jour et les flammes qu’elles rapporteraient', () async {
    await creerModuleValide(base, ml, 'Régression');
    final serie = await seances().serieDuJour(ml);
    final attendues = (await seances().flammes()).gainPossible(await seances().points(serie.cartes.map((c) => c.id)));
    final prevus = await depot().prevoirSoir();
    expect(prevus.first.quand, DateTime(2026, 12, 2, 20));
    expect(prevus.first.total, 3);
    expect(prevus.first.flammes, attendues);
    expect(attendues, greaterThan(0));
    expect(
      {for (final r in prevus) DateTime(r.quand.year, r.quand.month, r.quand.day)},
      hasLength(prevus.length),
      reason: 'CA-4 : un rappel du soir par jour au plus',
    );
    expect(prevus, hasLength(7), reason: 'ce soir et les six suivants');
  });

  test('US-95 CA-2 : une séance commencée, seules les cartes qui restent comptent', () async {
    await creerModuleValide(base, ml, 'Régression');
    final serie = await seances().serieDuJour(ml);
    final id = await seances().commencer(ml, serie);
    await seances().reduire(id, [serie.cartes.last.id]);
    expect((await depot().prevoirSoir()).first.total, 1);
  });

  test('US-95 CA-3 : la séance du jour terminée, pas de rappel ce soir ; rien à réviser, aucun', () async {
    expect(await depot().prevoirSoir(), isEmpty, reason: 'aucune carte');
    await creerModuleValide(base, ml, 'Régression');
    final id = await seances().commencer(ml, await seances().serieDuJour(ml));
    await seances().terminer(id);
    expect((await depot().prevoirSoir()).first.quand, DateTime(2026, 12, 3, 20));
  });

  test('US-95 CA-2 : le titre et le texte de la notification', () {
    RappelPrevu soir(int cartes, int flammes) => RappelPrevu(
      quand: DateTime(2026, 12, 2, 20),
      parCours: [('Machine learning', cartes)],
      aRevoir: cartes,
      nouvelles: 0,
      flammes: flammes,
    );
    expect(titreRappelSoir(soir(8, 24)), '🔥 Il reste 8 cartes à réviser');
    expect(texteRappelSoir(soir(8, 24)), 'Terminez vos révisions pour gagner vos 24 flammes du jour !');
    expect(titreRappelSoir(soir(1, 1)), '🔥 Il reste 1 carte à réviser');
    expect(texteRappelSoir(soir(1, 1)), 'Terminez vos révisions pour gagner votre flamme du jour !');
  });

  test('US-95 CA-2 : le rappel du soir se programme même sans rappel du matin, avec ses flammes à gagner', () async {
    await creerModuleValide(base, ml, 'Régression');
    final notifieur = NotifieurFactice()..autorisation = true;
    final rappels = Rappels(depot(), notifieur, dessiner: (r) async => Uint8List(0));
    await rappels.reprogrammer();
    expect(notifieur.programmes, isEmpty, reason: 'le rappel du matin est désactivé au départ');
    expect(notifieur.programmesSoir, hasLength(7));
    expect(notifieur.programmesSoir!.first.flammes, greaterThan(0));

    notifieur.autorisation = false;
    await rappels.reprogrammer();
    expect(notifieur.programmesSoir, isEmpty, reason: 'sans autorisation, rien n’est programmé');
  });
}

// Le rappel du matin (US-35) et le rappel du soir (US-95) : les heures choisies, gardées dans les paramètres, et les
// rappels prévus des prochains matins et soirs. Une notification programmée ne peut plus changer : son texte et son image sont préparés d'avance, à
// l'ouverture de l'application et en fin de séance (reprogrammation), pour les sept prochains matins.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:sqflite/sqflite.dart';

import 'depot_cours.dart';
import 'depot_seances.dart';
import '../regles/flammes.dart' show calculerFlammes;
import 'schema.dart' show maintenant;

/// Une heure du jour : 8 h 00.
typedef HeureRappel = ({int heure, int minute});

/// « 8 h 00 », « 7 h 05 ».
String heureEnClair(HeureRappel h) => '${h.heure} h ${h.minute.toString().padLeft(2, '0')}';

/// Un rappel prévu : quand, et ce qu'il dira (CA-4, CA-5).
class RappelPrevu {
  const RappelPrevu({
    required this.quand,
    required this.parCours,
    required this.aRevoir,
    required this.nouvelles,
    this.minutes,
    this.flammes,
  });

  final DateTime quand;

  /// Le nombre de cartes de chaque cours qui en a, dans l'ordre des cours.
  final List<(String, int)> parCours;
  final int aRevoir;
  final int nouvelles;

  /// La durée estimée, d'après les séances passées (US-26 CA-7) ; null avant la première séance.
  final int? minutes;

  /// Le soir (US-95) : les flammes que rapporteraient les cartes qui restent ; null le matin.
  final int? flammes;

  int get total => aRevoir + nouvelles;
}

/// « 12 cartes à revoir aujourd'hui » (CA-4).
String titreRappel(RappelPrevu r) =>
    r.total > 1 ? '${r.total} cartes à revoir aujourd’hui' : '${r.total} carte à revoir aujourd’hui';

/// « Machine learning 9 · Python 3. Environ 6 min. » (CA-4).
String texteRappel(RappelPrevu r) {
  final cours = [for (final (nom, n) in r.parCours) '$nom $n'].join(' · ');
  return r.minutes == null ? '$cours.' : '$cours. Environ ${r.minutes} min.';
}

/// « 🔥 Il reste 8 cartes à réviser » (US-95 CA-2) : la flamme en tête, visible notification repliée (essai du 18/12 :
/// une image des flammes rendait mal).
String titreRappelSoir(RappelPrevu r) =>
    r.total > 1 ? '🔥 Il reste ${r.total} cartes à réviser' : '🔥 Il reste ${r.total} carte à réviser';

/// « Terminez vos révisions pour gagner vos 24 flammes du jour ! » (US-95 CA-2, décision du 18/12 : sans le jour de
/// suite, toujours vrai, même quand le jour de grâce est disponible).
String texteRappelSoir(RappelPrevu r) => switch (r.flammes) {
  final n? when n > 1 => 'Terminez vos révisions pour gagner vos $n flammes du jour !',
  1 => 'Terminez vos révisions pour gagner votre flamme du jour !',
  _ => 'Terminez vos révisions pour gagner vos flammes du jour !',
};

HeureRappel? _lireHeure(String? v) {
  if (v == null) return null;
  final [h, m] = v.split(':');
  return (heure: int.parse(h), minute: int.parse(m));
}

String? _ecrireHeure(HeureRappel? h) =>
    h == null ? null : '${h.heure.toString().padLeft(2, '0')}:${h.minute.toString().padLeft(2, '0')}';

class DepotRappel {
  DepotRappel(this._base, {DateTime Function()? horloge}) : _horloge = horloge ?? DateTime.now;

  final Database _base;
  final DateTime Function() _horloge;

  /// Nombre de matins programmés d'avance : la semaine qui vient.
  static const joursPrevus = 7;

  /// L'heure du rappel ; null : désactivé (CA-1).
  Future<HeureRappel?> heure() async =>
      _lireHeure((await _base.query('parametres', columns: ['heure_rappel'])).single['heure_rappel'] as String?);

  /// Règle l'heure du rappel, ou le désactive avec null (CA-1, CA-2).
  Future<void> regler(HeureRappel? h) => _base.rawUpdate(
    'UPDATE parametres SET heure_rappel = ?, date_modification = $maintenant WHERE parametres_id = 1',
    [_ecrireHeure(h)],
  );

  /// L'heure du rappel du soir, 20 h au départ ; null : désactivé (US-95 CA-1).
  Future<HeureRappel?> heureSoir() async => _lireHeure(
    (await _base.query('parametres', columns: ['heure_rappel_soir'])).single['heure_rappel_soir'] as String?,
  );

  /// Règle l'heure du rappel du soir, ou le désactive avec null (US-95 CA-1).
  Future<void> reglerSoir(HeureRappel? h) => _base.rawUpdate(
    'UPDATE parametres SET heure_rappel_soir = ?, date_modification = $maintenant WHERE parametres_id = 1',
    [_ecrireHeure(h)],
  );

  /// Les rappels des [jours] prochains matins, à l'heure réglée (CA-4) : la série de chaque cours non archivé, comme
  /// elle serait composée ce matin-là. Ce matin, un cours dont la séance est terminée ne compte pas, et une séance en
  /// pause compte ses cartes restantes ; un matin sans carte n'a pas de rappel (CA-6). Vide si désactivé.
  Future<List<RappelPrevu>> prevoir({int jours = joursPrevus}) async {
    final h = await heure();
    return h == null ? const [] : _prevoir(h, jours: jours);
  }

  /// Les rappels des [jours] prochains soirs (US-95) : comme le matin, les cartes qui restent de la série du jour, et
  /// les flammes qu'elles rapporteraient ce jour-là. Une séance terminée retire le rappel de son soir (CA-3), puisque
  /// la fin d'une séance reprogramme ; un soir sans carte n'a pas de rappel. Vide si désactivé.
  Future<List<RappelPrevu>> prevoirSoir({int jours = joursPrevus}) async {
    final h = await heureSoir();
    return h == null ? const [] : _prevoir(h, jours: jours, avecFlammes: true);
  }

  Future<List<RappelPrevu>> _prevoir(HeureRappel h, {required int jours, bool avecFlammes = false}) async {
    final cours = await DepotCours(_base).lister();
    final seances = DepotSeances(_base, horloge: _horloge);
    final parCarte = await seances.dureeParCarte();
    final comptees = avecFlammes ? await seances.seancesComptees() : null;
    final maintenant = _horloge();
    final rappels = <RappelPrevu>[];
    for (var i = 0; i < jours; i++) {
      final quand = DateTime(maintenant.year, maintenant.month, maintenant.day + i, h.heure, h.minute);
      if (!quand.isAfter(maintenant)) continue;
      final parCours = <(String, int)>[];
      final ids = <int>[];
      var aRevoir = 0, nouvelles = 0;
      for (final c in cours) {
        SerieDuJour serie;
        final duJour = i == 0 ? await seances.seanceDuJour(c.id) : null;
        if (duJour != null) {
          if (duJour.terminee || duJour.restantes.estVide) continue;
          serie = duJour.restantes;
        } else {
          serie = await serieDuJourDe(_base, c.id, quand);
        }
        if (serie.taille == 0) continue;
        parCours.add((c.nom, serie.taille));
        ids.addAll(serie.cartes.map((c) => c.id));
        aRevoir += serie.aRevoir.length;
        nouvelles += serie.nouvelles.length;
      }
      if (parCours.isEmpty) continue;
      final total = aRevoir + nouvelles;
      rappels.add(
        RappelPrevu(
          quand: quand,
          parCours: parCours,
          aRevoir: aRevoir,
          nouvelles: nouvelles,
          minutes: parCarte == null ? null : math.max(1, (parCarte.inSeconds * total / 60).round()),
          // Les flammes de ce jour-là, sans séance d'ici là : sinon la fin de séance aurait reprogrammé.
          flammes: comptees == null
              ? null
              : calculerFlammes(comptees, aujourdhui: quand).gainPossible(await seances.points(ids)),
        ),
      );
    }
    return rappels;
  }
}

/// Les notifications d'Android (CA-3 à CA-5, CA-7) : l'autorisation, et les rappels programmés. Une doublure les
/// remplace dans les tests.
abstract class Notifieur {
  /// Prépare les notifications ; [ouvrir] est appelé quand on touche une notification ou « Réviser ».
  Future<void> initialiser(void Function() ouvrir);

  /// Android laisse-t-il Strata afficher des notifications ?
  Future<bool> autorise();

  /// Demande l'autorisation (la fenêtre d'Android) ; rend la réponse.
  Future<bool> demanderAutorisation();

  /// Ouvre la page de Strata dans les réglages d'Android.
  Future<void> ouvrirReglages();

  /// Android laisse-t-il Strata programmer ses rappels à l'heure pile (« Alarmes et rappels », US-35 CA-8) ? Sinon,
  /// le téléphone peut les retarder jusqu'à une heure.
  Future<bool> heurePile();

  /// Ouvre la page « Alarmes et rappels » d'Android ; rend la réponse, au retour.
  Future<bool> autoriserHeurePile();

  /// Remplace les rappels programmés : ceux du matin, chacun avec l'image de sa carte du jour, et ceux du soir
  /// (US-95), sans image.
  Future<void> remplacer(List<(RappelPrevu, Uint8List)> rappels, {List<RappelPrevu> soirs = const []});
}

/// Reprogramme les rappels (CA-4) : à l'ouverture de l'application, en fin de séance, et quand un réglage change.
class Rappels {
  Rappels(this.depot, this.notifieur, {required this.dessiner});

  final DepotRappel depot;
  final Notifieur notifieur;

  /// Dessine l'image de la carte du jour d'un rappel (CA-5).
  final Future<Uint8List> Function(RappelPrevu) dessiner;

  Future<void> reprogrammer() async {
    if (!await notifieur.autorise()) {
      debugPrint('US-35 : aucun rappel (notifications non autorisées)');
      await notifieur.remplacer(const []);
      return;
    }
    final prevus = await depot.prevoir();
    final soirs = await depot.prevoirSoir();
    await notifieur.remplacer([for (final r in prevus) (r, await dessiner(r))], soirs: soirs);
    // Pour l'essai sur le téléphone : ce qui a été programmé (journal d'Android).
    debugPrint(
      'US-35 : ${prevus.length} rappels du matin, ${soirs.length} du soir programmés'
      '${soirs.isEmpty ? '' : ', le premier soir le ${soirs.first.quand} (${soirs.first.total} cartes, '
                '${soirs.first.flammes} flammes)'}',
    );
  }
}

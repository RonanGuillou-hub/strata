// Le rappel du matin (US-35) : l'heure choisie, gardée dans les paramètres, et les rappels prévus des prochains
// matins. Une notification programmée ne peut plus changer : son texte et son image sont préparés d'avance, à
// l'ouverture de l'application et en fin de séance (reprogrammation), pour les sept prochains matins.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:sqflite/sqflite.dart';

import 'depot_cours.dart';
import 'depot_seances.dart';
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
  });

  final DateTime quand;

  /// Le nombre de cartes de chaque cours qui en a, dans l'ordre des cours.
  final List<(String, int)> parCours;
  final int aRevoir;
  final int nouvelles;

  /// La durée estimée, d'après les séances passées (US-26 CA-7) ; null avant la première séance.
  final int? minutes;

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

class DepotRappel {
  DepotRappel(this._base, {DateTime Function()? horloge}) : _horloge = horloge ?? DateTime.now;

  final Database _base;
  final DateTime Function() _horloge;

  /// Nombre de matins programmés d'avance : la semaine qui vient.
  static const joursPrevus = 7;

  /// L'heure du rappel ; null : désactivé (CA-1).
  Future<HeureRappel?> heure() async {
    final v = (await _base.query('parametres', columns: ['heure_rappel'])).single['heure_rappel'] as String?;
    if (v == null) return null;
    final [h, m] = v.split(':');
    return (heure: int.parse(h), minute: int.parse(m));
  }

  /// Règle l'heure du rappel, ou le désactive avec null (CA-1, CA-2).
  Future<void> regler(HeureRappel? h) => _base.rawUpdate(
    'UPDATE parametres SET heure_rappel = ?, date_modification = $maintenant WHERE parametres_id = 1',
    [h == null ? null : '${h.heure.toString().padLeft(2, '0')}:${h.minute.toString().padLeft(2, '0')}'],
  );

  /// Les rappels des [jours] prochains matins, à l'heure réglée (CA-4) : la série de chaque cours non archivé, comme
  /// elle serait composée ce matin-là. Ce matin, un cours dont la séance est terminée ne compte pas, et une séance en
  /// pause compte ses cartes restantes ; un matin sans carte n'a pas de rappel (CA-6). Vide si désactivé.
  Future<List<RappelPrevu>> prevoir({int jours = joursPrevus}) async {
    final h = await heure();
    if (h == null) return const [];
    final cours = await DepotCours(_base).lister();
    final seances = DepotSeances(_base, horloge: _horloge);
    final parCarte = await seances.dureeParCarte();
    final maintenant = _horloge();
    final rappels = <RappelPrevu>[];
    for (var i = 0; i < jours; i++) {
      final quand = DateTime(maintenant.year, maintenant.month, maintenant.day + i, h.heure, h.minute);
      if (!quand.isAfter(maintenant)) continue;
      final parCours = <(String, int)>[];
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

  /// Remplace les rappels programmés par [rappels], chacun avec l'image de sa carte du jour.
  Future<void> remplacer(List<(RappelPrevu, Uint8List)> rappels);
}

/// Reprogramme les rappels (CA-4) : à l'ouverture de l'application, en fin de séance, et quand le réglage change.
class Rappels {
  Rappels(this.depot, this.notifieur, {required this.dessiner});

  final DepotRappel depot;
  final Notifieur notifieur;

  /// Dessine l'image de la carte du jour d'un rappel (CA-5).
  final Future<Uint8List> Function(RappelPrevu) dessiner;

  Future<void> reprogrammer() async {
    if (await depot.heure() == null || !await notifieur.autorise()) {
      debugPrint('US-35 : aucun rappel (désactivé ou notifications non autorisées)');
      await notifieur.remplacer(const []);
      return;
    }
    final prevus = await depot.prevoir();
    await notifieur.remplacer([for (final r in prevus) (r, await dessiner(r))]);
    // Pour l'essai sur le téléphone : ce qui a été programmé (journal d'Android).
    debugPrint(
      'US-35 : ${prevus.length} rappels programmés${prevus.isEmpty ? '' : ', le premier le ${prevus.first.quand} '
                '(${prevus.first.total} cartes)'}',
    );
  }
}

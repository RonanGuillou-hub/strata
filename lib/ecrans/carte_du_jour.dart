import 'package:material_ui/material_ui.dart';

import '../donnees/depot_cours.dart';
import '../donnees/depot_modules.dart';
import '../donnees/depot_seances.dart';
import '../configuration.dart' show couleursDeTest;
import '../theme/couleurs_strata.dart';
import 'barre_seance.dart';
import 'changements.dart';
import 'flamme.dart';
import '../regles/flammes.dart' show Flammes;

/// Vert de la part « nouvelles » des barres (règle de couleur du 27/11/2026) ; l'ambre marque ce qui est à revoir.
const vertBarre = Color(0xFF5BD27A);

/// Ce que la carte du jour dit, tous cours confondus (US-11 CA-5, CA-6, CA-10, CA-11).
sealed class EtatDuJour {
  const EtatDuJour();
}

/// Au moins un cours a des cartes à réviser ou à reprendre aujourd'hui : un bloc par cours (cas A3 à A5).
class JourAReviser extends EtatDuJour {
  const JourAReviser(this.blocs, {this.encore = const []});
  final List<BlocDuJour> blocs;

  /// Les séances de plus des cours déjà terminés aujourd'hui, proposées dessous (US-70).
  final List<BlocDuJour> encore;
}

/// Un cours dans la carte du jour : sa série du jour, ou les cartes restantes de la séance en pause [reprise]
/// (US-15 CA-8, cas A5).
class BlocDuJour {
  const BlocDuJour(this.cours, this.serie, {this.reprise, this.points = 0});
  final Cours cours;
  final SerieDuJour serie;
  final SeanceOuverte? reprise;

  /// La somme des paliers des cartes de [serie] : ce que vaut la séance, avant le multiplicateur (US-92 CA-5).
  final int points;
}

/// La séance du jour est terminée : la carte passe au vert et en donne le score (US-15 CA-9, cas A6), cumulé sur
/// la journée (US-43 CA-5). [encore] : les séances de plus proposées dessous, une par cours (US-43 CA-1, CA-4).
class JourTermine extends EtatDuJour {
  const JourTermine(this.seances, {this.encore = const []});
  final List<(Cours, SeanceOuverte, ProchaineRevision?)> seances;
  final List<BlocDuJour> encore;
}

/// Aucun module validé et débloqué : la carte dit pourquoi, et mène au module à faire avancer (cas A2, CA-5).
/// [module] est le premier module généré (« Vérifier ») ou en préparation (« Ouvrir ») ; null si le cours n'a
/// pas encore de module.
class JourEnAttente extends EtatDuJour {
  const JourEnAttente(this.cours, this.module);
  final Cours cours;
  final Module? module;
}

/// Rien aujourd'hui : la prochaine révision prévue (cas A7, CA-6).
class JourAJour extends EtatDuJour {
  const JourAJour(this.prochaine);
  final ProchaineRevision? prochaine;
}

const _jours = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
const _mois = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin', //
  'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
];
const _joursCourts = ['Lun.', 'Mar.', 'Mer.', 'Jeu.', 'Ven.', 'Sam.', 'Dim.'];
const _moisCourts = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];

/// « lundi 30 novembre », « mardi 1er décembre ».
String dateLongue(DateTime d) => '${_jours[d.weekday - 1]} ${d.day == 1 ? '1er' : d.day} ${_mois[d.month - 1]}';

/// « Dim. 29 nov. ».
String dateCourte(DateTime d) => '${_joursCourts[d.weekday - 1]} ${d.day} ${_moisCourts[d.month - 1]}';

String _cartes(int n) => n > 1 ? '$n cartes' : '$n carte';

/// La carte du jour, au bout de l'onglet Révisions (maquette de l'accueil, version 10) : dégradé marine et couches,
/// pastille « Aujourd'hui », nom du cours en titre ; plus claire quand il n'y a rien à lancer. Sur ce fond foncé,
/// le bouton plein est blanc : exception à la charte des boutons.
class CarteDuJour extends StatelessWidget {
  const CarteDuJour({
    super.key,
    required this.etat,
    required this.aujourdhui,
    required this.reviser,
    required this.ouvrir,
    this.dureeParCarte,
    this.revoir,
    this.flammes,
  });

  final EtatDuJour etat;

  /// Les flammes (US-92) : le gain de chaque séance, à gagner ou gagné ; null : pas de pastille.
  final Flammes? flammes;

  /// Durée moyenne d'une carte dans les séances passées : la carte du jour en tire la durée estimée de la séance
  /// (US-26 CA-7) ; null avant la première séance.
  final Duration? dureeParCarte;
  final DateTime aujourdhui;
  final void Function(Cours) reviser;

  /// Ouvre le module à faire avancer, ou le cours s'il n'a pas de module.
  final void Function(Cours, Module?) ouvrir;

  /// « Revoir » la séance terminée d'aujourd'hui sur ce cours (US-31 CA-1) ; null : pas de bouton.
  final void Function(Cours)? revoir;

  @override
  Widget build(BuildContext context) {
    final calme = etat is! JourAReviser;
    final vert = etat is JourTermine;
    final contenu = <Widget>[
      _Tete(date: dateCourte(aujourdhui)),
      ...switch (etat) {
        JourAReviser(:final blocs) => [
          for (final (i, b) in blocs.indexed) ...[
            if (i > 0) const Divider(height: 1, color: Color(0x33FFFFFF)),
            _Bloc(
              cours: b.cours,
              serie: b.serie,
              reprise: b.reprise,
              petit: blocs.length > 1,
              reviser: () => reviser(b.cours),
              dureeParCarte: dureeParCarte,
              gain: flammes == null || b.points == 0 ? null : flammes!.gainPossible(b.points),
            ),
          ],
        ],
        JourTermine(:final seances) => [
          for (final (i, (cours, seance, prochaine)) in seances.indexed) ...[
            if (i > 0) const Divider(height: 1, color: Color(0x33FFFFFF)),
            ..._terminee(context, cours, seance, prochaine),
          ],
        ],
        JourEnAttente(:final cours, :final module) => _attente(cours, module),
        JourAJour(:final prochaine) => _aJour(prochaine),
      },
    ];
    return Container(
      key: const ValueKey('carte-du-jour'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: const Alignment(-0.6, -1),
          end: const Alignment(0.6, 1),
          colors: vert
              ? const [Color(0xFF1C7D33), Color(0xFF135F27), Color(0xFF0A4119)]
              : calme
              ? const [
                  couleursDeTest ? Color(0xFF9F5BB8) : Color(0xFF3A5BAE),
                  couleursDeTest ? Color(0xFF6A2480) : Color(0xFF1B3478),
                  couleursDeTest ? Color(0xFF45125A) : Color(0xFF0D2257),
                ]
              : [
                  couleursDeTest ? Color(0xFF8E3BAE) : Color(0xFF1E3F94),
                  CouleursStrata.marineCharte,
                  couleursDeTest ? Color(0xFF22042B) : Color(0xFF000C2B),
                ],
          stops: calme ? const [0, .6, 1] : const [0, .58, 1],
        ),
        boxShadow: [
          BoxShadow(
            color: (vert ? const Color(0xFF0F5A24) : CouleursStrata.marine).withValues(alpha: .35),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Le logo de l'application en filigrane, en bas à droite (demande de l'utilisateur, 29/11 : à la place des
          // strates en escalier), débordant un peu de la carte.
          const Positioned(right: -28, bottom: -22, width: 180, height: 170, child: FiligraneCarte()),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, w) in contenu.indexed) ...[if (i > 0) const SizedBox(height: 10), w],
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _attente(Cours cours, Module? module) {
    final (String detail, String bouton, IconData icone) = switch (module) {
      Module(etatPreparation: EtatPreparation.genere) => (
        'Les ${_cartes(module.nbCartes)} de ${module.nom} attendent votre vérification. '
            'Validez le module pour commencer les séances.',
        'Vérifier',
        Icons.fact_check_outlined,
      ),
      Module() => (
        '${module.nom} est en préparation. Ajoutez ses documents et générez ses cartes pour commencer les séances.',
        'Ouvrir',
        Icons.folder_open_outlined,
      ),
      null => (
        'Ce cours n’a pas encore de module. Ajoutez-en un pour commencer les séances.',
        'Ouvrir',
        Icons.folder_open_outlined,
      ),
    };
    return [
      _NomCours(cours.nom),
      const _LigneIcone(icone: Icons.pending_actions, ambre: true, titre: 'Rien à réviser pour l’instant'),
      Text(detail, style: const TextStyle(fontSize: 15, height: 1.4, color: Color(0xEBFFFFFF))),
      Align(
        alignment: Alignment.centerRight,
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: CouleursStrata.blanc,
            side: const BorderSide(color: CouleursStrata.blanc, width: 1.5),
          ),
          onPressed: () => ouvrir(cours, module),
          icon: Icon(icone),
          label: Text(bouton),
        ),
      ),
    ];
  }

  /// Séance terminée (US-15 CA-9, cas A6) : score, barre de la séance, durée et prochaine séance ; « Revoir », à
  /// contour blanc, en bas à droite, ouvre la séance revue (US-31 CA-1).
  List<Widget> _terminee(BuildContext context, Cours cours, SeanceOuverte seance, ProchaineRevision? prochaine) {
    final justes = seance.justes;
    final fausses = seance.resultats.length - justes;
    final minutes = (seance.duree.inSeconds / 60).round();
    final duree = minutes < 1 ? 'moins d’une minute' : '$minutes min';
    final demain = DateTime(aujourdhui.year, aujourdhui.month, aujourdhui.day + 1);
    final suite = prochaine == null
        ? ''
        : ' · prochaine séance ${prochaine.jour == demain ? 'demain' : dateLongue(prochaine.jour)}, '
              '${_cartes(prochaine.nbCartes)}';
    Widget legende(Color c, String texte) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(texte, style: const TextStyle(fontSize: 14, color: Color(0xEBFFFFFF))),
        ),
      ],
    );
    final gain = flammes?.gainDuJour(cours.id) ?? 0;
    return [
      _NomCours(cours.nom, fin: gain > 0 ? GainFlammes(gain, aGagner: false) : null),
      // Le vert de la carte dit que la séance est faite : la ligne « Séance terminée » n'est plus dite qu'au lecteur
      // d'écran (essai d'US-92 du 16/12 : elle alourdissait la carte).
      Semantics(key: const ValueKey('seance-terminee'), label: 'Séance terminée', child: const SizedBox.shrink()),
      Semantics(
        label: 'Score : $justes ${justes > 1 ? 'justes' : 'juste'} sur ${seance.resultats.length}',
        excludeSemantics: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text.rich(
              TextSpan(
                style: Theme.of(context).textTheme.displayLarge?.copyWith(
                  fontSize: 52,
                  height: 1,
                  color: CouleursStrata.blanc,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                children: [
                  TextSpan(text: '$justes'),
                  TextSpan(
                    text: '/${seance.resultats.length}',
                    style: const TextStyle(fontSize: 26, color: Color(0xCCFFFFFF)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              justes > 1 ? 'justes' : 'juste',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 18, color: const Color(0xE6FFFFFF)),
            ),
          ],
        ),
      ),
      BarreSeance(resultats: seance.resultats, total: seance.resultats.length, hauteur: 10),
      Wrap(
        spacing: 14,
        runSpacing: 4,
        children: [
          if (justes > 0) legende(vertBarre, justes > 1 ? '$justes justes' : '1 juste'),
          if (fausses > 0)
            legende(
              CouleursStrata.ambre,
              fausses > 1 ? '$fausses fausses, à revoir bientôt' : '1 fausse, à revoir bientôt',
            ),
        ],
      ),
      // Les changements d'état de la séance, sous un filet (US-16 CA-2) ; rien sans changement (CA-3).
      if (seance.changements.isNotEmpty)
        Column(
          key: const ValueKey('changements'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Divider(height: 1, thickness: 1, color: Color(0x47FFFFFF)),
            for (final c in seance.changements) ...[const SizedBox(height: 8), LigneChangement(changement: c)],
          ],
        ),
      Row(
        children: [
          Expanded(
            child: Text('$duree$suite', style: const TextStyle(fontSize: 14, color: Color(0xCCFFFFFF))),
          ),
          if (revoir case final r?) ...[
            const SizedBox(width: 12),
            Semantics(
              label: 'Revoir la séance du ${dateLongue(aujourdhui)}',
              button: true,
              excludeSemantics: true,
              onTap: () => r(cours),
              child: OutlinedButton.icon(
                key: ValueKey('revoir-${cours.id}'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: CouleursStrata.blanc,
                  side: const BorderSide(color: CouleursStrata.blanc, width: 1.5),
                  minimumSize: const Size(0, 44),
                ),
                onPressed: () => r(cours),
                icon: const Icon(Icons.visibility_outlined),
                label: const Text('Revoir'),
              ),
            ),
          ],
        ],
      ),
    ];
  }

  List<Widget> _aJour(ProchaineRevision? prochaine) => [
    const _LigneIcone(icone: Icons.event_available, titre: 'Tout est à jour'),
    Text.rich(
      TextSpan(
        style: const TextStyle(fontSize: 15, height: 1.4, color: Color(0xEBFFFFFF)),
        children: [
          const TextSpan(text: 'Aucune carte à revoir ni nouvelle aujourd’hui.'),
          if (prochaine != null) ...[
            const TextSpan(text: ' Prochaine révision '),
            TextSpan(
              text: dateLongue(prochaine.jour),
              style: const TextStyle(fontWeight: FontWeight.w700, color: CouleursStrata.blanc),
            ),
            TextSpan(text: ' : ${_cartes(prochaine.nbCartes)}.'),
          ],
        ],
      ),
    ),
  ];
}

/// Pastille « Aujourd'hui » (ambre plein, texte marine) et la date.
class _Tete extends StatelessWidget {
  const _Tete({required this.date});
  final String date;

  @override
  // Wrap : en grande police, la date passe sous la pastille au lieu de déborder (US-91 CA-6).
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 6,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: CouleursStrata.ambre, borderRadius: BorderRadius.circular(999)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.today, size: 15, color: CouleursStrata.surAmbre),
            SizedBox(width: 4),
            Text(
              'Aujourd’hui',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: .5,
                color: CouleursStrata.surAmbre,
              ),
            ),
          ],
        ),
      ),
      Text(
        date,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xCCFFFFFF)),
      ),
    ],
  );
}

class _NomCours extends StatelessWidget {
  const _NomCours(this.nom, {this.fin});
  final String nom;

  /// À droite du nom : la pastille du gain de flammes (US-92 CA-5, CA-6).
  final Widget? fin;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(Icons.school, size: 20, color: CouleursStrata.ambre),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          nom,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: CouleursStrata.blanc),
        ),
      ),
      if (fin case final f?) ...[const SizedBox(width: 8), f],
    ],
  );
}

class _LigneIcone extends StatelessWidget {
  const _LigneIcone({required this.icone, required this.titre, this.ambre = false});
  final IconData icone;
  final String titre;
  final bool ambre;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: ambre ? CouleursStrata.ambre : const Color(0x29FFFFFF),
        ),
        child: Icon(icone, color: ambre ? CouleursStrata.surAmbre : CouleursStrata.blanc),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          titre,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 22, color: CouleursStrata.blanc),
        ),
      ),
    ],
  );
}

/// Un cours à réviser : nom, nombre de cartes en grand, part à revoir (ambre) et nouvelles (vert), « Réviser ».
class _Bloc extends StatelessWidget {
  const _Bloc({
    required this.cours,
    required this.serie,
    this.reprise,
    required this.petit,
    required this.reviser,
    this.dureeParCarte,
    this.gain,
  });
  final Cours cours;
  final Duration? dureeParCarte;
  final SerieDuJour serie;

  /// Les flammes que rapportera la séance une fois terminée (US-92 CA-5) ; null : pas de pastille.
  final int? gain;

  /// La séance en pause dont [serie] est le reste (US-15 CA-8) : « à reprendre », ce qui est fait, « Reprendre ».
  final SeanceOuverte? reprise;
  final bool petit;
  final VoidCallback reviser;

  @override
  Widget build(BuildContext context) {
    final revoir = serie.aRevoir.length;
    final nouvelles = serie.nouvelles.length;
    // Les parts nouvelles de la légende : détaillées dans un cours de langue (US-81 CA-5), sinon « N nouvelles ».
    final partsNouvelles = [
      if (!serie.detaillee && nouvelles > 0) nouvelles > 1 ? '$nouvelles nouvelles' : '1 nouvelle',
      if (serie.detaillee && serie.motsNouveaux > 0)
        serie.motsNouveaux > 1 ? '${serie.motsNouveaux} mots nouveaux' : '1 mot nouveau',
      if ((serie.deGrammaire ?? 0) > 0) '${serie.deGrammaire} de grammaire',
      if (serie.deDocuments > 0) '${serie.deDocuments} de documents',
    ];
    // Ce que lit le lecteur d'écran : une part vide n'est pas dite dans un cours de langue (US-81 CA-8).
    final composition = serie.detaillee
        ? [if (revoir > 0) '$revoir à revoir', ...partsNouvelles].join(', ')
        : '$revoir à revoir, ${nouvelles > 1 ? '$nouvelles nouvelles' : '$nouvelles nouvelle'}';
    Widget pastille(Color c) => Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: c, shape: BoxShape.circle),
    );
    Widget legende(Color c, String texte) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        pastille(c),
        const SizedBox(width: 6),
        Text(texte, style: const TextStyle(fontSize: 14, color: Color(0xEBFFFFFF))),
      ],
    );
    return Semantics(
      container: true,
      label:
          '${cours.nom} : ${_cartes(serie.taille)} ${reprise == null ? 'à réviser' : 'à reprendre'}, $composition'
          '${gain == null ? '' : ', ${flammesDites(gain!, aGagner: true)}'}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(child: _NomCours(cours.nom, fin: gain == null ? null : GainFlammes(gain!, aGagner: true))),
          const SizedBox(height: 8),
          ExcludeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '${serie.taille}',
                  key: ValueKey('nb-${cours.id}'),
                  style: Theme.of(context).textTheme.displayLarge?.copyWith(
                    fontSize: petit ? 44 : 60,
                    height: 1,
                    color: CouleursStrata.blanc,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    reprise != null
                        ? (serie.taille > 1 ? 'cartes à reprendre' : 'carte à reprendre')
                        : (serie.taille > 1 ? 'cartes à réviser' : 'carte à réviser'),
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontSize: 18, color: const Color(0xE6FFFFFF)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: SizedBox(
              height: 10,
              child: Row(
                children: [
                  if (revoir > 0)
                    Expanded(
                      flex: revoir,
                      child: const ColoredBox(color: CouleursStrata.ambre),
                    ),
                  if (revoir > 0 && nouvelles > 0) const SizedBox(width: 3),
                  if (nouvelles > 0)
                    Expanded(
                      flex: nouvelles,
                      child: const ColoredBox(color: vertBarre),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          ExcludeSemantics(
            child: Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                if (revoir > 0) legende(CouleursStrata.ambre, '$revoir à revoir'),
                for (final part in partsNouvelles) legende(vertBarre, part),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: reprise != null
                    ? Text(_arretee(reprise!), style: const TextStyle(fontSize: 14, color: Color(0xCCFFFFFF)))
                    : dureeParCarte == null
                    ? const SizedBox.shrink()
                    : Text(
                        dureeEstimee(serie.taille, dureeParCarte!),
                        key: ValueKey('duree-${cours.id}'),
                        style: const TextStyle(fontSize: 14, color: Color(0xCCFFFFFF)),
                      ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                key: ValueKey('reviser-${cours.id}'),
                style: FilledButton.styleFrom(
                  backgroundColor: CouleursStrata.blanc,
                  foregroundColor: CouleursStrata.marineCharte,
                  elevation: 2,
                ),
                onPressed: reviser,
                icon: const Icon(Icons.play_arrow),
                label: Text(reprise == null ? 'Réviser' : 'Reprendre'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// « Environ 10 min » : la durée estimée d'une séance de [cartes] cartes, d'après la durée moyenne d'une carte dans
/// les séances passées (US-26 CA-7), arrondie à la minute, une minute au moins.
String dureeEstimee(int cartes, Duration parCarte) {
  final minutes = (cartes * parCarte.inMilliseconds / 60000).round();
  return 'Environ ${minutes < 1 ? 1 : minutes} min';
}

/// « Arrêtée à 8 h 12 · 8 sur 20 déjà révisées » (cas A5 de la maquette de l'accueil).
String _arretee(SeanceOuverte s) {
  final faites = s.resultats.length;
  final fait = '$faites sur ${s.serie.length} déjà ${faites > 1 ? 'révisées' : 'révisée'}';
  final heure = s.derniereActivite?.toLocal();
  if (heure == null) return fait;
  return 'Arrêtée à ${heure.hour} h ${heure.minute.toString().padLeft(2, '0')} · $fait';
}

/// Le logo de l'application (la toque) en fond des listes (liste des modules, onglet Cours), en silhouette marine
/// très légère, en bas à droite et débordant comme sur la carte du jour, fixe pendant le défilement (demande de l'utilisateur du 30/11). Les lignes sont blanches et
/// opaques : leurs textes gardent leur contraste. Décoratif : masqué au lecteur d'écran, ne capte aucun appui.
class FiligraneFond extends StatelessWidget {
  const FiligraneFond({super.key, this.margeBas = 0});

  /// Ce qui couvre le bas de l'écran en plus de la barre de navigation d'Android (le menu de l'accueil).
  final double margeBas;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      // En bas à droite, débordant du bord droit, comme sur la carte du jour (demande de l'utilisateur du 1/12),
      // au-dessus de la barre de navigation d'Android, qui le cachait (essai du 1/12).
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewPaddingOf(context).bottom + margeBas),
        child: Align(
          alignment: Alignment.bottomRight,
          child: Transform.translate(
            offset: const Offset(40, 0),
            child: SizedBox(
              width: 260,
              height: 245,
              child: Opacity(
                key: const ValueKey('filigrane-fond'),
                opacity: .06,
                child: ColorFiltered(
                  colorFilter: ColorFilter.mode(CouleursStrata.marine, BlendMode.srcIn),
                  child: Image.asset('assets/images/strata-toque.png', fit: BoxFit.contain, excludeFromSemantics: true),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Le logo de l'application (la toque) en silhouette blanche translucide : sur le marine, ses strates marine
/// disparaîtraient ; en blanc, il se lit sur les trois fonds de la carte (marine, bleu clair, vert), et sur la carte
/// d'un cours de l'onglet Progression (US-19 CA-8). Décoratif : masqué au lecteur d'écran.
class FiligraneCarte extends StatelessWidget {
  const FiligraneCarte({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Opacity(
      key: const ValueKey('filigrane'),
      opacity: .13,
      child: ColorFiltered(
        colorFilter: const ColorFilter.mode(CouleursStrata.blanc, BlendMode.srcIn),
        child: Image.asset('assets/images/strata-toque.png', fit: BoxFit.contain, excludeFromSemantics: true),
      ),
    ),
  );
}

/// Le bloc « Encore », sous la carte du jour terminée (US-43, proposition de l'utilisateur du 4/12/2026) : compact, au
/// fond translucide parce que facultatif (l'ambre reste à ce qui est à faire), le texte et le bouton à plein
/// contraste, relié à la carte du jour par le trait du fil. Une ligne par cours : « Nouvelle révision de 14 cartes ? »,
/// « Biologie · 4 à revoir, 10 nouvelles », « Réviser » à contour, ou « Reprendre » pour une séance de plus en pause.
class BlocEncore extends StatelessWidget {
  const BlocEncore({super.key, required this.blocs, required this.reviser, this.flammes});

  final List<BlocDuJour> blocs;

  /// Les flammes (US-92 CA-5) : ce que rapporterait chaque séance de plus.
  final Flammes? flammes;
  final void Function(Cours) reviser;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      key: const ValueKey('encore'),
      padding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
      decoration: BoxDecoration(
        color: CouleursStrata.marine.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: CouleursStrata.marine.withValues(alpha: .14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, b) in blocs.indexed) ...[
            if (i > 0) Divider(height: 1, color: CouleursStrata.marine.withValues(alpha: .14)),
            _LigneEncore(
              bloc: b,
              reviser: () => reviser(b.cours),
              theme: theme,
              gain: flammes == null || b.points == 0 ? null : flammes!.gainPossible(b.points),
            ),
          ],
        ],
      ),
    );
  }
}

class _LigneEncore extends StatelessWidget {
  const _LigneEncore({required this.bloc, required this.reviser, required this.theme, this.gain});

  final BlocDuJour bloc;
  final int? gain;
  final VoidCallback reviser;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final s = bloc.serie;
    final parts = [
      if (s.aRevoir.isNotEmpty) '${s.aRevoir.length} à revoir',
      if (s.nouvelles.isNotEmpty) s.nouvelles.length > 1 ? '${s.nouvelles.length} nouvelles' : '1 nouvelle',
    ];
    final libelle = bloc.reprise == null ? 'Réviser' : 'Reprendre';
    // Une question, qui dit que c'est facultatif (essai du 4/12/2026, à la place de « Encore 10 cartes »).
    final cartes = s.taille > 1 ? 'de ${s.taille} cartes' : 'd’une carte';
    final titre = bloc.reprise == null ? 'Nouvelle révision $cartes ?' : 'Reprendre la révision $cartes ?';
    return Semantics(
      label: [
        titre,
        bloc.cours.nom,
        parts.join(', '),
        if (gain case final g?) flammesDites(g, aGagner: true),
        libelle,
      ].join(', '),
      button: true,
      excludeSemantics: true,
      onTap: reviser,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titre,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: CouleursStrata.marine,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${bloc.cours.nom} · ${parts.join(', ')}',
                    style: theme.textTheme.bodyMedium?.copyWith(color: CouleursStrata.marine),
                  ),
                  if (gain case final g?) ...[const SizedBox(height: 2), GainFlammesClair(g)],
                ],
              ),
            ),
            const SizedBox(width: 12),
            OutlinedButton.icon(
              key: ValueKey('encore-${bloc.cours.id}'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: reviser,
              icon: const Icon(Icons.play_arrow),
              label: Text(libelle),
            ),
          ],
        ),
      ),
    );
  }
}

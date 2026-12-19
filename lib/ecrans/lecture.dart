// La lecture à voix haute (US-65, maquette du 11 décembre 2026, variante B) : les essais et leurs étoiles, dans la
// carte, puis le grand bouton rond « Lire », « J'ai fini » ou « Relire ».
import 'package:material_ui/material_ui.dart';

import '../donnees/depot_seances.dart' show CarteDeSeance;
import '../donnees/ecoute.dart';
import '../regles/exercices_mot.dart' show MotCompare;
import '../regles/lecture.dart';
import '../theme/couleurs_strata.dart';
import 'composants_carte.dart';
import 'reponse_tapee.dart' show GrandBoutonRond, HautParleur;

/// Une lecture : ce que le téléphone a compris, et son enregistrement.
typedef EssaiLecture = ({String texte, LectureComprise resultat, String? son});

enum EtapeLecture { attente, demarrage, ecoute, conclusion }

/// Les lectures de la carte affichée.
class ControleurLecture extends ChangeNotifier {
  ControleurLecture({this.ecoute = const Ecoute()});
  final Ecoute ecoute;

  var etape = EtapeLecture.attente;

  /// Ce que le téléphone comprend, à mesure.
  var partiel = '';
  var essais = const <EssaiLecture>[];

  /// La dernière écoute n'a rien donné : elle ne compte pas.
  EchecEcoute? echec;
  var _ferme = false;

  /// La meilleure lecture ; null avant la première.
  EssaiLecture? get meilleur =>
      essais.isEmpty ? null : essais.reduce((a, b) => b.resultat.etoiles > a.resultat.etoiles ? b : a);
  bool get reussi => (meilleur?.resultat.etoiles ?? 0) >= etoilesReussite;
  bool get fini => essais.length >= essaisLecture;

  void _passerA(EtapeLecture suivante) {
    if (_ferme) return;
    etape = suivante;
    notifyListeners();
  }

  /// Écoute une lecture de [phrase] ; rend l'essai, ou null s'il n'a rien donné (voir [echec]).
  Future<EssaiLecture?> lire(String phrase, {required String langue}) async {
    if (etape != EtapeLecture.attente || fini) return null;
    partiel = '';
    echec = null;
    _passerA(EtapeLecture.demarrage);
    final r = await ecoute.ecouter(
      langue,
      debut: () => _passerA(EtapeLecture.ecoute),
      partiel: (texte) {
        partiel = texte;
        _passerA(etape);
      },
    );
    if (_ferme) return null;
    EssaiLecture? essai;
    if (r.echec == null) {
      essai = (texte: r.texte, resultat: comparerLecture(phrase, r.texte, langue: langue), son: r.son);
      essais = [...essais, essai];
    } else if (r.echec != EchecEcoute.annulee) {
      echec = r.echec;
    }
    _passerA(EtapeLecture.attente);
    return essai;
  }

  Future<void> finir() async {
    if (etape != EtapeLecture.ecoute) return;
    _passerA(EtapeLecture.conclusion);
    await ecoute.finir();
  }

  Future<void> annuler() async {
    if (etape != EtapeLecture.attente) await ecoute.annuler();
  }

  /// La carte suivante : les enregistrements s'effacent (CA-5).
  void vider() {
    if (essais.isEmpty && echec == null) return;
    essais = const [];
    echec = null;
    ecoute.effacer();
    notifyListeners();
  }

  @override
  void dispose() {
    _ferme = true;
    if (etape != EtapeLecture.attente || essais.isNotEmpty) ecoute.effacer();
    super.dispose();
  }
}

/// La phrase à lire, ses mots non compris marqués, son haut-parleur, puis sa traduction.
class PhraseALire extends StatelessWidget {
  const PhraseALire({super.key, required this.carte, this.mots, this.ecouter});
  final CarteDeSeance carte;
  final List<MotCompare>? mots;
  final VoidCallback? ecouter;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: mots == null || mots!.every((m) => !m.differe)
                ? QuestionCarte(carte.reponse)
                : Text.rich(
                    motsMarques(mots!),
                    key: const ValueKey('question'),
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontSize: 18, height: 1.5, color: CouleursStrata.marine),
                  ),
          ),
          if (ecouter != null) HautParleur(ecouter: ecouter!),
        ],
      ),
      if (!carte.sansTraduction) ...[
        const SizedBox(height: 4),
        Text(carte.question, style: TextStyle(fontSize: 15, color: CouleursStrata.texteSecondaire)),
      ],
    ],
  );
}

/// Les mots marqués : sur fond ambre pâle, gras et soulignés, jamais par la couleur seule (CA-4).
TextSpan motsMarques(List<MotCompare> mots) => TextSpan(
  children: [
    for (final (i, m) in mots.indexed) ...[
      if (i > 0) const TextSpan(text: ' '),
      TextSpan(
        text: m.mot,
        style: m.differe
            ? TextStyle(
                fontWeight: FontWeight.w700,
                backgroundColor: CouleursStrata.etatAmbre,
                decoration: TextDecoration.underline,
              )
            : null,
      ),
    ],
  ],
);

/// Les étoiles d'une lecture : pleines en ambre, vides au trait gris.
class EtoilesLecture extends StatelessWidget {
  const EtoilesLecture(this.etoiles, {super.key, this.sur = 5});
  final int etoiles;

  /// Le nombre d'étoiles : 5, ou moins pour une phrase courte à l'entraînement (US-96).
  final int sur;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$etoiles ${etoiles > 1 ? 'étoiles' : 'étoile'} sur $sur',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= sur; i++)
          Icon(
            i <= etoiles ? Icons.star : Icons.star_border,
            size: 18,
            color: i <= etoiles ? CouleursStrata.ambre : CouleursStrata.grisMoyen,
          ),
      ],
    ),
  );
}

/// Sous la phrase : les essais, l'écoute en cours ou ce que le téléphone a compris, et les gestes secondaires.
class ZoneLecture extends StatelessWidget {
  const ZoneLecture({
    super.key,
    required this.controleur,
    required this.rejouer,
    this.lire,
    this.relire,
    this.compterJuste,
  });
  final ControleurLecture controleur;
  final ValueChanged<String> rejouer;

  /// Le grand bouton rond, tant que la carte n'est pas jugée ; null : pas de bouton.
  final VoidCallback? lire;

  /// « Relire » une phrase
  /// réussie ; « Compter juste » ; null : pas de bouton.
  final VoidCallback? relire;
  final VoidCallback? compterJuste;

  @override
  Widget build(BuildContext context) {
    final c = controleur;
    final dernier = c.essais.lastOrNull?.resultat;
    Widget bouton(VoidCallback action, IconData icone, String libelle) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Center(
        child: OutlinedButton.icon(onPressed: action, icon: Icon(icone), label: Text(libelle)),
      ),
    );
    final libre = c.etape == EtapeLecture.attente;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (c.echec case final e?) ...[_Echec(e), const SizedBox(height: 12)],
        Row(
          children: [
            for (var i = 0; i < essaisLecture; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: _Essai(numero: i + 1, essai: c.essais.elementAtOrNull(i), rejouer: rejouer),
              ),
            ],
          ],
        ),
        if (!libre || lire != null) ...[
          const SizedBox(height: 12),
          Center(
            child: switch (c.etape) {
              EtapeLecture.ecoute => GrandBoutonRond(icone: Icons.stop, libelle: 'J’ai fini', action: c.finir),
              EtapeLecture.attente => GrandBoutonRond(
                icone: Icons.mic,
                libelle: c.essais.isEmpty ? 'Lire' : 'Relire',
                action: lire,
              ),
              _ => const GrandBoutonRond(icone: Icons.mic, libelle: 'Un instant…', action: null),
            },
          ),
        ],
        if (c.etape == EtapeLecture.ecoute || c.etape == EtapeLecture.conclusion) ...[
          const SizedBox(height: 12),
          _EnEcoute(controleur: c),
        ] else if (dernier != null && dernier.etoiles == 5)
          const _Bravo()
        else if (dernier != null) ...[
          const SizedBox(height: 12),
          RubriqueCarte('Compris : ${dernier.compris} ${dernier.compris > 1 ? 'mots' : 'mot'} sur ${dernier.total}'),
          Text.rich(
            motsMarques(dernier.comprise),
            key: const ValueKey('compris'),
            style: TextStyle(fontSize: 16, height: 1.5, color: CouleursStrata.texte),
          ),
        ],
        if (libre) ...[
          if (relire case final r?) bouton(r, Icons.mic_none, 'Relire'),
          if (compterJuste case final j?) bouton(j, Icons.thumb_up_outlined, 'Compter juste'),
        ],
      ],
    );
  }
}

/// La case d'un essai : ses étoiles, et un petit haut-parleur ; un appui fait réentendre sa lecture (CA-5).
class _Essai extends StatelessWidget {
  const _Essai({required this.numero, required this.essai, required this.rejouer});
  final int numero;
  final EssaiLecture? essai;
  final ValueChanged<String> rejouer;

  @override
  Widget build(BuildContext context) {
    final son = essai?.son;
    final titre = TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: CouleursStrata.marine);
    final etoiles = essai?.resultat.etoiles;
    return Semantics(
      label: etoiles == null
          ? 'Essai $numero, à venir'
          : 'Essai $numero, $etoiles ${etoiles > 1 ? 'étoiles' : 'étoile'} sur 5${son == null ? '' : ', s’écouter'}',
      button: son != null,
      onTap: son == null ? null : () => rejouer(son),
      excludeSemantics: true,
      child: Material(
        key: ValueKey('essai-$numero'),
        color: etoiles == null ? Colors.transparent : CouleursStrata.codeFond,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: CouleursStrata.filet),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: son == null ? null : () => rejouer(son),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Essai $numero', style: titre),
                        if (son != null) ...[
                          const SizedBox(width: 4),
                          Icon(Icons.volume_up, size: 18, color: CouleursStrata.marine),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  if (etoiles == null)
                    Text('à venir', style: TextStyle(fontSize: 13, color: CouleursStrata.texteSecondaire))
                  else
                    FittedBox(fit: BoxFit.scaleDown, child: EtoilesLecture(etoiles)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EnEcoute extends StatelessWidget {
  const _EnEcoute({required this.controleur});
  final ControleurLecture controleur;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: CouleursStrata.etatBleu, borderRadius: BorderRadius.circular(12)),
    child: Column(
      children: [
        Icon(Icons.graphic_eq, size: 40, color: CouleursStrata.marine),
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(
            controleur.partiel.isNotEmpty
                ? '${controleur.partiel}…'
                : controleur.etape == EtapeLecture.ecoute
                ? 'Je vous écoute…'
                : 'Un instant…',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, color: CouleursStrata.texte),
          ),
        ),
      ],
    ),
  );
}

class _Bravo extends StatelessWidget {
  const _Bravo();

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: CouleursStrata.vertClair,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: CouleursStrata.vertFonce, width: 1.5),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.check_circle, size: 20, color: CouleursStrata.vertFonce),
        SizedBox(width: 8),
        Flexible(
          child: Text(
            'Tous les mots compris !',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: CouleursStrata.vertTexte),
          ),
        ),
      ],
    ),
  );
}

/// L'essai qui n'a rien donné, sur ambre pâle : il ne compte pas (CA-7).
class _Echec extends StatelessWidget {
  const _Echec(this.echec);
  final EchecEcoute echec;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: CouleursStrata.etatAmbre,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: CouleursStrata.ambre, width: 1.5),
    ),
    child: Row(
      children: [
        Icon(Icons.mic_off_outlined, color: CouleursStrata.marine),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            '${switch (echec) {
              EchecEcoute.rien => 'Je n’ai rien entendu.',
              EchecEcoute.connexion => 'Pas de connexion.',
              _ => 'Le téléphone n’a pas pu écouter.',
            }} Cet essai ne compte pas.',
            style: TextStyle(fontSize: 15, color: CouleursStrata.marine),
          ),
        ),
      ],
    ),
  );
}

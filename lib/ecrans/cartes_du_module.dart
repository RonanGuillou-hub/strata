// Écran 9, les cartes du module et leur décision (US-09 ; maquette de l'écran 9 validée le 1/12/2026, variante A) :
// la liste filtrable des cartes, puis la carte ouverte comme à la vérification ; en lecture pour un module validé.
import 'navigation.dart';

import 'package:material_ui/material_ui.dart';

import '../donnees/depot_verification.dart';
import '../theme/couleurs_strata.dart';
import 'carte_a_la_main.dart';
import 'carte_du_jour.dart' show FiligraneFond;
import 'composants_carte.dart';
import 'notification.dart';
import 'titre_barre.dart';
import 'verification.dart';
import 'signalement.dart';
import 'selection_mot.dart';

/// Les filtres de la liste, en icônes avec leur nombre (CA-5, remarque de l'utilisateur) ; le lecteur d'écran dit
/// leur nom.
enum FiltreCartes {
  toutes(Icons.all_inclusive, 'Toutes', null),
  aVerifier(Icons.fact_check_outlined, 'À vérifier', Decision.aVerifier),
  acceptees(Icons.check, 'Acceptées', Decision.acceptee),
  rejetees(Icons.close, 'Rejetées', Decision.rejetee);

  const FiltreCartes(this.icone, this.nom, this.decision);
  final IconData icone;
  final String nom;
  final Decision? decision;

  bool garde(CarteAVerifier c) => decision == null || c.decision == decision;
}

class EcranCartesDuModule extends StatefulWidget {
  const EcranCartesDuModule({
    super.key,
    required this.moduleId,
    required this.nomModule,
    required this.depot,
    required this.lecture,
    this.nomCours,
    this.ajouterMot,
  });

  /// « Ajouter aux mots » depuis une carte ouverte, dans un cours de langue (US-79) ; null sinon.
  final AjouterMot? ajouterMot;

  final int moduleId;
  final String nomModule;
  final DepotVerification depot;

  /// Module validé : les décisions sont définitives (CA-4).
  final bool lecture;

  /// Le cours du module, en sous-titre de la barre (US-25 CA-7).
  final String? nomCours;

  @override
  State<EcranCartesDuModule> createState() => _EtatCartesDuModule();
}

class _EtatCartesDuModule extends State<EcranCartesDuModule> {
  List<CarteAVerifier>? _cartes;
  var _filtre = FiltreCartes.toutes;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final cartes = await widget.depot.cartes(widget.moduleId);
    if (mounted) setState(() => _cartes = cartes);
  }

  /// Une carte touchée s'ouvre comme à la vérification (CA-2) ; une décision changée revient avec son annonce.
  Future<void> _ouvrir(CarteAVerifier carte) async {
    final annonce = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => EcranCarteChoisie(
          carteId: carte.id,
          nomModule: widget.nomModule,
          depot: widget.depot,
          lecture: widget.lecture,
          nomCours: widget.nomCours,
          ajouterMot: widget.ajouterMot,
        ),
      ),
    );
    await _charger();
    if (annonce != null && mounted) signaler(context, annonce, nature: NatureNotification.confirmation);
  }

  /// Le « + » flottant ouvre le formulaire d'une carte écrite à la main (US-46 CA-1) ; enregistrée, elle vient en
  /// tête de la liste et la notification verte le dit (CA-4).
  Future<void> _ajouter() async {
    final ajoutee = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EcranCarteALaMain(
          moduleId: widget.moduleId,
          nomModule: widget.nomModule,
          depot: widget.depot,
          nomCours: widget.nomCours,
        ),
      ),
    );
    if (ajoutee != true || !mounted) return;
    setState(() => _filtre = FiltreCartes.toutes);
    await _charger();
    if (mounted) signaler(context, 'Carte ajoutée au module', nature: NatureNotification.confirmation);
  }

  /// « Vérifier » reprend la vérification à la première carte à vérifier (CA-3).
  Future<void> _verifier() async {
    await Navigator.of(context).push(
      MaterialPageRoute<int>(
        builder: (_) => EcranVerification(
          moduleId: widget.moduleId,
          nomModule: widget.nomModule,
          depot: widget.depot,
          nomCours: widget.nomCours,
          ajouterMot: widget.ajouterMot,
        ),
      ),
    );
    await _charger();
  }

  @override
  Widget build(BuildContext context) {
    final cartes = _cartes;
    final filtres = [
      for (final f in FiltreCartes.values)
        if (!(widget.lecture && f == FiltreCartes.aVerifier)) f,
    ];
    final aVerifier = cartes?.where(FiltreCartes.aVerifier.garde).length ?? 0;
    final visibles = cartes?.where(_filtre.garde).toList() ?? const <CarteAVerifier>[];
    final groupes = grouperParMot(visibles);
    return Scaffold(
      appBar: AppBar(
        leading: const RetourEtAccueil(),
        leadingWidth: largeurRetourEtAccueil,
        title: TitreModule('Cartes · ${widget.nomModule}', nomCours: widget.nomCours),
        actions: const [BoutonSignaler()],
      ),
      backgroundColor: CouleursStrata.grisClair,
      // L'écran 9 ne s'ouvre que pour un module généré ou validé : le « + » y est toujours (US-46 CA-1).
      floatingActionButton: FloatingActionButton(
        key: const ValueKey('ajouter-carte'),
        tooltip: 'Ajouter une carte',
        onPressed: _ajouter,
        child: const Icon(Icons.add),
      ),
      body: cartes == null
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                const Positioned.fill(child: FiligraneFond()),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.lecture)
                      Padding(
                        key: ValueKey('note-lecture'),
                        padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: Row(
                          children: [
                            Icon(Icons.verified_outlined, size: 20, color: CouleursStrata.marine),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Module validé : les décisions sont définitives.',
                                style: TextStyle(fontSize: 14, color: CouleursStrata.texte),
                              ),
                            ),
                          ],
                        ),
                      ),
                    RangeeFiltres(
                      filtres: [
                        for (final f in filtres)
                          BoutonFiltre(
                            cle: 'filtre-${f.name}',
                            icone: f.icone,
                            nom: f.nom,
                            nombre: cartes.where(f.garde).length,
                            actif: f == _filtre,
                            choisir: () => setState(() => _filtre = f),
                          ),
                      ],
                    ),
                    Expanded(
                      child: visibles.isEmpty
                          ? Center(
                              child: Text('Aucune carte ici.', style: TextStyle(color: CouleursStrata.texteSecondaire)),
                            )
                          : ListView.separated(
                              key: const ValueKey('liste-cartes'),
                              // La dernière carte s'arrête au-dessus de la barre de navigation d'Android (essai du 1/12).
                              // Et sous le « + » flottant (US-46 CA-1).
                              padding: EdgeInsets.fromLTRB(12, 4, 12, 88 + MediaQuery.viewPaddingOf(context).bottom),
                              itemCount: groupes.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 8),
                              itemBuilder: (_, i) => switch (groupes[i]) {
                                [final c] when c.mot == null => LigneCarte(carte: c, ouvrir: () => _ouvrir(c)),
                                final groupe => GroupeDuMot(
                                  cartes: groupe,
                                  toutes: [
                                    for (final c in cartes)
                                      if (c.mot?.id == groupe.first.mot!.id) c,
                                  ],
                                  ouvrir: _ouvrir,
                                ),
                              },
                            ),
                    ),
                  ],
                ),
              ],
            ),
      bottomNavigationBar: widget.lecture || aVerifier == 0
          ? null
          : DecoratedBox(
              key: const ValueKey('barre-actions'),
              decoration: BoxDecoration(
                color: CouleursStrata.fond,
                border: Border(top: BorderSide(color: CouleursStrata.filet)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: _verifier,
                    icon: const Icon(Icons.fact_check_outlined),
                    label: const Text('Vérifier'),
                  ),
                ),
              ),
            ),
    );
  }
}

/// La rangée des filtres en tête d'une liste (écran 9, séance revue, liste des modules, onglet Cours) : sur un
/// bandeau bleu pâle qui la distingue de la liste (remarque de l'utilisateur du 2/12), puis un trait sous lequel la
/// liste défile (remarque du 1/12).
class RangeeFiltres extends StatelessWidget {
  const RangeeFiltres({super.key, required this.filtres});
  final List<Widget> filtres;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ColoredBox(
        key: const ValueKey('bande-filtres'),
        color: CouleursStrata.etatBleu,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              for (final (i, f) in filtres.indexed) ...[if (i > 0) const SizedBox(width: 6), f],
            ],
          ),
        ),
      ),
      Divider(key: ValueKey('trait-filtres'), height: 1, thickness: 1, color: CouleursStrata.filet),
    ],
  );
}

/// Un filtre d'une liste de cartes (écran 9, séance revue d'US-31) : son icône et son nombre, 48 dp de haut,
/// marine plein quand il est choisi ; le lecteur d'écran dit son nom.
class BoutonFiltre extends StatelessWidget {
  const BoutonFiltre({
    super.key,
    required this.cle,
    required this.icone,
    required this.nom,
    required this.nombre,
    required this.actif,
    required this.choisir,
  });
  final String cle;
  final IconData icone;
  final String nom;
  final int nombre;
  final bool actif;
  final VoidCallback choisir;

  @override
  Widget build(BuildContext context) {
    final encre = actif ? CouleursStrata.surMarine : CouleursStrata.marine;
    return Semantics(
      button: true,
      selected: actif,
      label: '$nom, $nombre',
      onTap: choisir,
      excludeSemantics: true,
      child: Material(
        color: actif ? CouleursStrata.marine : CouleursStrata.fond,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: actif ? CouleursStrata.marine : CouleursStrata.filet),
        ),
        child: InkWell(
          key: ValueKey(cle),
          borderRadius: BorderRadius.circular(8),
          onTap: choisir,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 64, minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icone, size: 20, color: encre),
                  const SizedBox(width: 6),
                  Text(
                    '$nombre',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: encre),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Une carte de l'écran 9 (US-09 CA-1) : sa question sur deux lignes, une ligne discrète (type, palier, échelon), sa
/// décision à droite si elle n'est pas acceptée ; fond vert si elle est retenue. Un appui l'ouvre.
class LigneCarte extends StatelessWidget {
  const LigneCarte({super.key, required this.carte, required this.ouvrir, this.marche});
  final CarteAVerifier carte;

  /// Dans le cadre d'un mot ([GroupeDuMot]) : la marche de la carte, à sa gauche, qui remplace son échelon écrit et sa
  /// coche.
  final Widget? marche;
  final VoidCallback ouvrir;

  @override
  Widget build(BuildContext context) {
    final (_, palier, _) = paliersCarte[carte.palierAffiche]!;
    final type = typeDeCarte(carte.type, qcm: carte.qcm, deDocument: carte.sujet == null).$2;
    final decision = switch (carte.decision) {
      Decision.aVerifier => 'à vérifier',
      Decision.acceptee => 'acceptée',
      Decision.rejetee => 'rejetée${carte.motif == null ? '' : ', ${carte.motif!.toLowerCase()}'}',
    };
    final echelon = carte.echelon;
    // Plus de rang (« 2 sur 5 ») : après la reconnaissance, les cartes d'un mot n'ont plus d'ordre (US-74 CA-5).
    final attend = echelon?.enAttente ?? false;
    final lueEchelon = attend ? ', après la reconnaissance' : '';
    return CadreLigneCarte(
      qcm: carte.qcm,
      type: carte.type,
      deDocument: carte.sujet == null,
      palier: carte.palierAffiche,
      question: carte.question,
      // Acceptée est l'état ordinaire : rien à dire. Seules « À vérifier » et « Rejetée » ont leur étiquette.
      marche: marche,
      droite: carte.retenue && marche != null
          ? null
          : carte.retenue
          ? Icon(Icons.check_circle, key: ValueKey('retenue'), size: 24, color: CouleursStrata.vertFonce)
          : carte.decision == Decision.acceptee
          ? null
          : _EtiquetteDecision(carte: carte),
      lecture:
          '$type, ${palier.toLowerCase()}, $decision${carte.retenue ? ', retenue' : ''}$lueEchelon${carte.aLaMain ? ', ajoutée à la main' : ''} : '
          '${carte.question}',
      ouvrir: ouvrir,
      // Retenue : le fond vert, et une coche pour ne pas s'en remettre à la seule couleur (demande du 10/12).
      fond: carte.retenue ? CouleursStrata.etatVert : CouleursStrata.fond,
      precisions: [
        if (attend) 'Après la reconnaissance',
        // US-56 : le sujet de grammaire d'une phrase à compléter.
        ?carte.sujet,
        // US-46 CA-4 : une carte écrite par l'apprenant le dit.
        if (carte.aLaMain) 'Ajoutée à la main',
      ],
    );
  }
}

/// Le cadre commun des lignes de carte (écran 9, séance revue d'US-31) : un [rang] s'il y en a un, la question sur
/// deux lignes, une étiquette à [droite] s'il y en a une, une ligne discrète (type, palier, [precisions]), puis une
/// ligne [dessous] s'il y en a une. Le lecteur d'écran dit [lecture] ; un appui ouvre la carte.
class CadreLigneCarte extends StatelessWidget {
  const CadreLigneCarte({
    super.key,
    required this.qcm,
    this.type = '',
    required this.palier,
    required this.question,
    required this.droite,
    required this.lecture,
    required this.ouvrir,
    this.rang,
    this.dessous,
    this.precisions = const [],
    this.fond,
    this.marche,
    this.deDocument = false,
  });
  final bool qcm;

  /// Tirée d'un module de documents d'un cours de langue (US-97) : le nom de son type.
  final bool deDocument;

  /// Le code du type de carte.
  final String type;
  final String palier;
  final String question;
  final Widget? droite;
  final String lecture;
  final VoidCallback ouvrir;
  final int? rang;
  final Widget? dessous;

  /// Suite de la ligne discrète, après le type et le palier : l'échelon, « Ajoutée à la main ».
  final List<String> precisions;
  final Color? fond;

  /// Dans le cadre d'un mot : la marche, à gauche, sur toute la hauteur ; la ligne n'a pas de cadre à elle.
  final Widget? marche;

  Widget _aCote(Widget contenu) => marche == null
      ? contenu
      : IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              marche!,
              Expanded(child: contenu),
            ],
          ),
        );

  @override
  Widget build(BuildContext context) {
    final (_, libellePalier, _) = paliersCarte[palier]!;
    return Semantics(
      button: true,
      label: lecture,
      onTap: ouvrir,
      excludeSemantics: true,
      child: Material(
        color: fond ?? CouleursStrata.fond,
        shape: marche != null
            ? null
            : RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: CouleursStrata.filet),
              ),
        child: InkWell(
          borderRadius: marche != null ? null : BorderRadius.circular(12),
          onTap: ouvrir,
          child: _aCote(
            Padding(
              padding: EdgeInsets.fromLTRB(marche == null ? 12 : 0, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (rang case final r?)
                        Padding(
                          padding: const EdgeInsets.only(top: 3, right: 8),
                          child: Text(
                            '$r',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: CouleursStrata.texteSecondaire,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      Expanded(
                        child: Text(
                          question,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontSize: 16,
                            height: 21 / 16,
                            fontWeight: FontWeight.w700,
                            color: CouleursStrata.marine,
                          ),
                        ),
                      ),
                      if (droite case final d?) ...[const SizedBox(width: 8), d],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [typeDeCarte(type, qcm: qcm, deDocument: deDocument).$2, libellePalier, ...precisions].join(' · '),
                    style: TextStyle(fontSize: 13, color: CouleursStrata.texteSecondaire),
                  ),
                  if (dessous case final d?) ...[const SizedBox(height: 6), d],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Les cartes de la liste, celles d'un même mot ensemble, de la première marche à la dernière (demande du 10/12), à la
/// place de la première d'entre elles ; les autres, seules.
List<List<CarteAVerifier>> grouperParMot(List<CarteAVerifier> cartes) {
  final groupes = <List<CarteAVerifier>>[];
  final parMot = <int, List<CarteAVerifier>>{};
  for (final c in cartes) {
    if (c.mot case final mot? when parMot.containsKey(mot.id)) {
      parMot[mot.id]!.add(c);
    } else {
      final groupe = [c];
      groupes.add(groupe);
      if (c.mot case final mot?) parMot[mot.id] = groupe;
    }
  }
  // Une carte rejetée n'a pas de marche : après les autres.
  int marche(CarteAVerifier c) => c.echelon?.rang ?? 99;
  for (final g in groupes) {
    g.sort((a, b) => marche(a) != marche(b) ? marche(a) - marche(b) : a.id - b.id);
  }
  return groupes;
}

/// Les cartes d'un même mot dans un seul cadre : le mot en tête et ce qui en est retenu, puis ses cartes reliées par
/// un fil, marche par marche.
class GroupeDuMot extends StatelessWidget {
  const GroupeDuMot({super.key, required this.cartes, required this.toutes, required this.ouvrir});

  /// Les cartes du mot que garde le filtre, dans l'ordre des marches.
  final List<CarteAVerifier> cartes;

  /// Toutes les cartes du mot, pour le compte des retenues.
  final List<CarteAVerifier> toutes;
  final void Function(CarteAVerifier carte) ouvrir;

  @override
  Widget build(BuildContext context) {
    final utiles = toutes.where((c) => c.decision != Decision.rejetee);
    final retenues = utiles.where((c) => c.retenue).length;
    final fini = retenues > 0 && retenues == utiles.length;
    return Material(
      key: ValueKey('mot-${cartes.first.mot!.id}'),
      color: CouleursStrata.fond,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: CouleursStrata.filet),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: fini ? CouleursStrata.etatVert : CouleursStrata.etatBleu,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      cartes.first.mot!.texte,
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: CouleursStrata.marine),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (retenues > 0)
                    Text(
                      '$retenues sur ${utiles.length} ${retenues > 1 ? 'retenues' : 'retenue'}',
                      style: TextStyle(fontSize: 13, color: CouleursStrata.texte),
                    ),
                ],
              ),
            ),
          ),
          for (final (i, c) in cartes.indexed)
            LigneCarte(
              carte: c,
              ouvrir: () => ouvrir(c),
              marche: _Marche(carte: c, premiere: i == 0, derniere: i == cartes.length - 1),
            ),
        ],
      ),
    );
  }
}

/// La marche d'une carte de mot : un rond, sur le fil qui relie les cartes du mot ; coche verte une fois retenue, marine
/// plein pour celles qu'on révise en ce moment, contour pour celles qui attendent. Sans numéro : après la
/// reconnaissance, les cartes d'un mot n'ont plus d'ordre (US-74 CA-5) ; un tiret pour une carte rejetée.
class _Marche extends StatelessWidget {
  const _Marche({required this.carte, required this.premiere, required this.derniere});
  final CarteAVerifier carte;
  final bool premiere;
  final bool derniere;

  @override
  Widget build(BuildContext context) {
    final rang = carte.echelon?.rang;
    final plein = carte.retenue ? CouleursStrata.vertFonce : CouleursStrata.marine;
    final rempli = carte.retenue || (carte.echelon?.active ?? false);
    Widget fil(bool visible) => Container(width: 2, color: visible ? CouleursStrata.filet : Colors.transparent);
    return SizedBox(
      width: 44,
      child: Column(
        children: [
          SizedBox(height: 10, child: fil(!premiere)),
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: rempli ? plein : CouleursStrata.fond,
              border: Border.all(color: rang == null ? CouleursStrata.grisMoyen : plein, width: 1.5),
            ),
            child: carte.retenue
                ? Icon(Icons.check, key: ValueKey('retenue'), size: 18, color: CouleursStrata.surMarine)
                : Text(
                    rang == null ? '–' : '',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1,
                      fontWeight: FontWeight.w700,
                      color: rempli ? CouleursStrata.surMarine : CouleursStrata.marine,
                    ),
                  ),
          ),
          Expanded(child: fil(!derniere)),
        ],
      ),
    );
  }
}

class _EtiquetteDecision extends StatelessWidget {
  const _EtiquetteDecision({required this.carte});
  final CarteAVerifier carte;

  @override
  Widget build(BuildContext context) {
    final (icone, texte, fond, rond) = switch (carte.decision) {
      Decision.acceptee => (Icons.check, 'Acceptée', CouleursStrata.etatVert, false),
      Decision.rejetee => (Icons.close, carte.motif ?? 'Rejetée', CouleursStrata.etatRouge, false),
      Decision.aVerifier => (Icons.fact_check_outlined, 'À vérifier', CouleursStrata.ambre, true),
    };
    return Container(
      key: ValueKey('decision-${carte.decision.name}'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(rond ? 999 : 4)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icone, size: 16, color: CouleursStrata.marine),
          const SizedBox(width: 5),
          Text(
            texte,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: CouleursStrata.marine),
          ),
        ],
      ),
    );
  }
}

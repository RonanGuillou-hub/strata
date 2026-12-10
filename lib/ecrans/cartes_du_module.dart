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
  });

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
    final visibles = cartes?.where(_filtre.garde).toList() ?? const [];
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
                      const Padding(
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
                          ? const Center(
                              child: Text('Aucune carte ici.', style: TextStyle(color: CouleursStrata.texteSecondaire)),
                            )
                          : ListView.separated(
                              key: const ValueKey('liste-cartes'),
                              // La dernière carte s'arrête au-dessus de la barre de navigation d'Android (essai du 1/12).
                              // Et sous le « + » flottant (US-46 CA-1).
                              padding: EdgeInsets.fromLTRB(12, 4, 12, 88 + MediaQuery.viewPaddingOf(context).bottom),
                              itemCount: visibles.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 8),
                              itemBuilder: (_, i) => LigneCarte(carte: visibles[i], ouvrir: () => _ouvrir(visibles[i])),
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
              decoration: const BoxDecoration(
                color: CouleursStrata.blanc,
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
      const Divider(key: ValueKey('trait-filtres'), height: 1, thickness: 1, color: CouleursStrata.filet),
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
    final encre = actif ? CouleursStrata.blanc : CouleursStrata.marine;
    return Semantics(
      button: true,
      selected: actif,
      label: '$nom, $nombre',
      onTap: choisir,
      excludeSemantics: true,
      child: Material(
        color: actif ? CouleursStrata.marine : CouleursStrata.blanc,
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

/// Une carte de l'écran 9 (US-09 CA-1) : ses étiquettes de type et de palier, sa décision à droite, sa question sur
/// deux lignes. Un appui l'ouvre.
class LigneCarte extends StatelessWidget {
  const LigneCarte({super.key, required this.carte, required this.ouvrir});
  final CarteAVerifier carte;
  final VoidCallback ouvrir;

  @override
  Widget build(BuildContext context) {
    final (_, palier, _) = paliersCarte[carte.palierAffiche]!;
    final type = carte.qcm ? 'QCM' : 'Question ouverte';
    final decision = switch (carte.decision) {
      Decision.aVerifier => 'à vérifier',
      Decision.acceptee => 'acceptée',
      Decision.rejetee => 'rejetée${carte.motif == null ? '' : ', ${carte.motif!.toLowerCase()}'}',
    };
    final echelon = carte.echelon;
    final etiquettes = [
      if (echelon != null)
        EtiquetteCarte(
          key: const ValueKey('echelon'),
          icone: Icons.stairs_outlined,
          libelle: '${echelon.rang} sur ${echelon.total}',
          fond: CouleursStrata.etatGris,
        ),
      if (echelon?.acquise ?? false)
        const EtiquetteCarte(
          key: ValueKey('acquise'),
          icone: Icons.done_all,
          libelle: 'Acquise',
          fond: CouleursStrata.etatVert,
        ),
      // US-46 CA-4 : une carte écrite par l'apprenant le dit, sous sa question.
      if (carte.aLaMain)
        const EtiquetteCarte(
          key: ValueKey('ajoutee-a-la-main'),
          icone: Icons.edit_note,
          libelle: 'Ajoutée à la main',
          fond: CouleursStrata.etatGris,
        ),
    ];
    final lueEchelon = echelon == null
        ? ''
        : ', échelon ${echelon.rang} sur ${echelon.total}${echelon.acquise ? ', acquise' : ''}';
    return CadreLigneCarte(
      qcm: carte.qcm,
      palier: carte.palierAffiche,
      question: carte.question,
      droite: _EtiquetteDecision(carte: carte),
      lecture:
          '$type, ${palier.toLowerCase()}, $decision$lueEchelon${carte.aLaMain ? ', ajoutée à la main' : ''} : '
          '${carte.question}',
      ouvrir: ouvrir,
      dessous: etiquettes.isEmpty ? null : Wrap(spacing: 6, runSpacing: 6, children: etiquettes),
    );
  }
}

/// Le cadre commun des lignes de carte (écran 9, séance revue d'US-31) : un [rang] s'il y en a un, les étiquettes de
/// type et de palier, une étiquette à [droite], la question sur deux lignes, puis une ligne [dessous] s'il y en a
/// une. Le lecteur d'écran dit [lecture] ; un appui ouvre la carte.
class CadreLigneCarte extends StatelessWidget {
  const CadreLigneCarte({
    super.key,
    required this.qcm,
    required this.palier,
    required this.question,
    required this.droite,
    required this.lecture,
    required this.ouvrir,
    this.rang,
    this.dessous,
  });
  final bool qcm;
  final String palier;
  final String question;
  final Widget droite;
  final String lecture;
  final VoidCallback ouvrir;
  final int? rang;
  final Widget? dessous;

  @override
  Widget build(BuildContext context) {
    final (iconePalier, libellePalier, _) = paliersCarte[palier]!;
    return Semantics(
      button: true,
      label: lecture,
      onTap: ouvrir,
      excludeSemantics: true,
      child: Material(
        color: CouleursStrata.blanc,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: CouleursStrata.filet),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: ouvrir,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (rang case final r?)
                      Padding(
                        padding: const EdgeInsets.only(top: 5, right: 8),
                        child: Text(
                          '$r',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: CouleursStrata.texteSecondaire,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          EtiquetteCarte(
                            icone: qcm ? Icons.checklist : Icons.short_text,
                            libelle: qcm ? 'QCM' : 'Ouverte',
                            fond: CouleursStrata.etatGris,
                          ),
                          EtiquetteCarte(icone: iconePalier, libelle: libellePalier, fond: CouleursStrata.etatBleu),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    droite,
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  question,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontSize: 16, height: 21 / 16, color: CouleursStrata.marine),
                ),
                if (dessous case final d?) ...[const SizedBox(height: 6), d],
              ],
            ),
          ),
        ),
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
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: CouleursStrata.marine),
          ),
        ],
      ),
    );
  }
}

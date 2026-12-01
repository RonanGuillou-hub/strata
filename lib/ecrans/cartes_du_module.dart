// Écran 9, les cartes du module et leur décision (US-09 ; maquette de l'écran 9 validée le 1/12/2026, variante A) :
// la liste filtrable des cartes, puis la carte ouverte comme à la vérification ; en lecture pour un module validé.
import 'navigation.dart';

import 'package:material_ui/material_ui.dart';

import '../donnees/depot_verification.dart';
import '../theme/couleurs_strata.dart';
import 'carte_du_jour.dart' show FiligraneFond;
import 'composants_carte.dart';
import 'notification.dart';
import 'titre_barre.dart';
import 'verification.dart';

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
      ),
      backgroundColor: CouleursStrata.grisClair,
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
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                      child: Row(
                        children: [
                          for (final f in filtres) ...[
                            if (f != filtres.first) const SizedBox(width: 6),
                            _Filtre(
                              filtre: f,
                              nombre: cartes.where(f.garde).length,
                              actif: f == _filtre,
                              choisir: () => setState(() => _filtre = f),
                            ),
                          ],
                        ],
                      ),
                    ),
                    // Un trait léger sépare les filtres de la liste (remarque de l'utilisateur du 1/12, règle générale).
                    const Divider(key: ValueKey('trait-filtres'), height: 9, thickness: 1, color: CouleursStrata.filet),
                    Expanded(
                      child: visibles.isEmpty
                          ? const Center(
                              child: Text('Aucune carte ici.', style: TextStyle(color: CouleursStrata.texteSecondaire)),
                            )
                          : ListView.separated(
                              key: const ValueKey('liste-cartes'),
                              // La dernière carte s'arrête au-dessus de la barre de navigation d'Android (essai du 1/12).
                              padding: EdgeInsets.fromLTRB(12, 4, 12, 24 + MediaQuery.viewPaddingOf(context).bottom),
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

/// Un filtre : son icône et son nombre, 48 dp de haut ; marine plein quand il est choisi.
class _Filtre extends StatelessWidget {
  const _Filtre({required this.filtre, required this.nombre, required this.actif, required this.choisir});
  final FiltreCartes filtre;
  final int nombre;
  final bool actif;
  final VoidCallback choisir;

  @override
  Widget build(BuildContext context) {
    final encre = actif ? CouleursStrata.blanc : CouleursStrata.marine;
    return Semantics(
      button: true,
      selected: actif,
      label: '${filtre.nom}, $nombre',
      excludeSemantics: true,
      child: Material(
        color: actif ? CouleursStrata.marine : CouleursStrata.blanc,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: actif ? CouleursStrata.marine : CouleursStrata.filet),
        ),
        child: InkWell(
          key: ValueKey('filtre-${filtre.name}'),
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
                  Icon(filtre.icone, size: 20, color: encre),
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

/// Une carte de la liste (CA-1) : ses étiquettes de type et de palier, sa décision à droite, sa question sur deux
/// lignes. Le lecteur d'écran la dit en une phrase (CA-6).
class LigneCarte extends StatelessWidget {
  const LigneCarte({super.key, required this.carte, required this.ouvrir});
  final CarteAVerifier carte;
  final VoidCallback ouvrir;

  @override
  Widget build(BuildContext context) {
    final (iconePalier, palier, _) = paliersCarte[carte.palierAffiche]!;
    final type = carte.qcm ? 'QCM' : 'Question ouverte';
    final decision = switch (carte.decision) {
      Decision.aVerifier => 'à vérifier',
      Decision.acceptee => 'acceptée',
      Decision.rejetee => 'rejetée${carte.motif == null ? '' : ', ${carte.motif!.toLowerCase()}'}',
    };
    return Semantics(
      button: true,
      label: '$type, ${palier.toLowerCase()}, $decision : ${carte.question}',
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
                    // Type et palier passent à la ligne s'il le faut ; la décision reste à droite.
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          EtiquetteCarte(
                            icone: carte.qcm ? Icons.checklist : Icons.short_text,
                            libelle: carte.qcm ? 'QCM' : 'Ouverte',
                            fond: CouleursStrata.etatGris,
                          ),
                          EtiquetteCarte(icone: iconePalier, libelle: palier, fond: CouleursStrata.etatBleu),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    _EtiquetteDecision(carte: carte),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  carte.question,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontSize: 16, height: 21 / 16, color: CouleursStrata.marine),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// La décision d'une carte : acceptée sur vert pâle, rejetée sur rouge clair avec son motif (demande de
/// l'utilisateur du 1/12), à vérifier en ambre plein (à faire, règle de couleur).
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

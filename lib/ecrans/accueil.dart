import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../donnees/cle_acces.dart';
import '../donnees/depot_cours.dart';
import '../donnees/depot_modules.dart';
import '../donnees/depot_generations.dart';
import '../donnees/depot_parametres.dart';
import '../donnees/service_ia.dart';
import '../regles/generateur.dart';
import '../theme/couleurs_strata.dart';
import '../theme/theme_strata.dart';
import 'lancement.dart';
import 'modules_du_cours.dart';
import 'nouveau_cours.dart';
import 'parametres.dart';

/// Écran 1, Accueil : la liste des cours et le bouton « + » pour en ajouter un (US-01, EF-01) ;
/// toucher un cours ouvre ses modules (US-02) ; la roue dentée ouvre les paramètres (US-21).
/// Les cartes du jour et le prochain cap de chaque cours viendront avec US-18 (EF-22).
class EcranAccueil extends StatefulWidget {
  const EcranAccueil({
    super.key,
    required this.depotCours,
    required this.depotModules,
    required this.depotCle,
    required this.depotParametres,
    this.serviceIa,
  });

  final DepotCours depotCours;
  final DepotModules depotModules;
  final DepotCle depotCle;
  final DepotParametres depotParametres;

  /// Service d'IA de la génération (US-05) : par internet, ou une doublure dans les tests.
  final ServiceIa? serviceIa;

  @override
  State<EcranAccueil> createState() => _EtatAccueil();
}

class _EtatAccueil extends State<EcranAccueil> {
  List<Cours>? _cours;

  /// La génération des cartes vit aussi longtemps que l'accueil, c'est-à-dire que l'application (US-05 CA-11).
  late final _generateur = Generateur(
    base: widget.depotModules.base,
    service: widget.serviceIa ?? ServiceIaHttp(),
    depotCle: widget.depotCle,
  );

  @override
  void initState() {
    super.initState();
    // Une génération restée « en cours » a été coupée par la fermeture de l'application (US-05 CA-7).
    DepotGenerations(widget.depotModules.base).nettoyerInterrompues();
    _charger();
  }

  Future<void> _charger() async {
    final cours = await widget.depotCours.lister();
    if (mounted) setState(() => _cours = cours);
  }

  Future<void> _ajouter() async {
    final cree = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => EcranNouveauCours(depotCours: widget.depotCours)));
    if (cree == true) await _charger();
  }

  Future<void> _ouvrir(Cours cours) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => EcranModulesDuCours(
        cours: cours,
        depotModules: widget.depotModules,
        generateur: _generateur,
        parametres: _parametres,
      ),
    ),
  );

  Future<void> _parametres() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => EcranParametres(depotCle: widget.depotCle, depotParametres: widget.depotParametres),
    ),
  );

  @override
  Widget build(BuildContext context) =>
      VueAccueil(cours: _cours, ajouter: _ajouter, ouvrir: _ouvrir, parametres: _parametres);
}

/// Ce que montre l'accueil, sans accès à la base (sert aussi aux aperçus dans VS Code).
/// [cours] vaut null pendant le chargement.
class VueAccueil extends StatelessWidget {
  const VueAccueil({super.key, required this.cours, required this.ajouter, this.ouvrir, this.parametres});

  final List<Cours>? cours;
  final VoidCallback ajouter;

  /// Ouvre les modules d'un cours ; absent dans les aperçus.
  final void Function(Cours)? ouvrir;

  /// Ouvre les paramètres ; absent dans les aperçus.
  final VoidCallback? parametres;

  @override
  Widget build(BuildContext context) {
    final liste = cours;
    // Pendant le chargement et sans cours, le logo reste à la place de l'écran de lancement (T-10 CA-6) :
    // il est posé sur tout l'écran, hors de la zone sûre, comme sur l'écran de lancement.
    final marque = liste == null || liste.isEmpty;
    return Scaffold(
      body: Stack(
        children: [
          if (marque)
            Positioned.fill(
              child: MarqueStrata(apparition: false, ecart: 16, dessous: liste == null ? null : const _Invitation()),
            ),
          SafeArea(
            child: Stack(
              children: [
                if (!marque)
                  Positioned.fill(
                    child: _ListeCours(cours: liste, ouvrir: ouvrir),
                  ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: IconButton(
                    onPressed: parametres,
                    tooltip: 'Paramètres',
                    icon: const Icon(Icons.settings_outlined, color: CouleursStrata.marine),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: ajouter,
        tooltip: 'Ajouter un cours',
        child: const Icon(Icons.add),
      ),
    );
  }
}

/// Premier lancement : invitation à créer un premier cours (US-01 CA-1), sous le logo et la devise (T-10 CA-6).
class _Invitation extends StatelessWidget {
  const _Invitation();

  @override
  Widget build(BuildContext context) => Text(
    'Créez votre premier cours avec le bouton « + ».',
    style: Theme.of(context).textTheme.bodyLarge,
    textAlign: TextAlign.center,
  );
}

class _ListeCours extends StatelessWidget {
  const _ListeCours({required this.cours, this.ouvrir});

  final List<Cours> cours;
  final void Function(Cours)? ouvrir;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    return ListView(
      // Marge du bas : le dernier cours reste visible au-dessus du bouton « + ».
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 96),
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8, bottom: 16),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Image.asset('assets/images/strata-logo.png', width: 140, semanticLabel: 'Strata'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 8, bottom: 8),
          child: Text('Mes cours', style: textes.titleLarge),
        ),
        for (final c in cours)
          Card(
            child: ListTile(
              title: Text(c.nom),
              subtitle: c.description == null ? null : Text(c.description!),
              onTap: ouvrir == null ? null : () => ouvrir!(c),
            ),
          ),
      ],
    );
  }
}

/// Aperçus de l'accueil dans VS Code (Widget Preview).
@Preview(name: 'Accueil, premier lancement', size: Size(390, 700))
Widget apercuAccueilVide() => _apercu(const []);

@Preview(name: 'Accueil, avec des cours', size: Size(390, 700))
Widget apercuAccueilCours() => _apercu(const [
  Cours(id: 1, nom: 'Machine learning', description: 'Preprocessing, régressions, classification'),
  Cours(id: 2, nom: 'Python'),
]);

Widget _apercu(List<Cours> cours) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: themeStrata(),
  home: VueAccueil(cours: cours, ajouter: () {}),
);

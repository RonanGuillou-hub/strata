import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../donnees/depot_cours.dart';
import '../donnees/depot_modules.dart';
import '../theme/theme_strata.dart';
import 'modules_du_cours.dart';
import 'nouveau_cours.dart';

/// Écran 1, Accueil : la liste des cours et le bouton « + » pour en ajouter un (US-01, EF-01) ;
/// toucher un cours ouvre ses modules (US-02).
/// Les cartes du jour et le prochain cap de chaque cours viendront avec US-18 (EF-22).
class EcranAccueil extends StatefulWidget {
  const EcranAccueil({super.key, required this.depotCours, required this.depotModules});

  final DepotCours depotCours;
  final DepotModules depotModules;

  @override
  State<EcranAccueil> createState() => _EtatAccueil();
}

class _EtatAccueil extends State<EcranAccueil> {
  List<Cours>? _cours;

  @override
  void initState() {
    super.initState();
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
      builder: (_) => EcranModulesDuCours(cours: cours, depotModules: widget.depotModules),
    ),
  );

  @override
  Widget build(BuildContext context) => VueAccueil(cours: _cours, ajouter: _ajouter, ouvrir: _ouvrir);
}

/// Ce que montre l'accueil, sans accès à la base (sert aussi aux aperçus dans VS Code).
/// [cours] vaut null pendant le chargement.
class VueAccueil extends StatelessWidget {
  const VueAccueil({super.key, required this.cours, required this.ajouter, this.ouvrir});

  final List<Cours>? cours;
  final VoidCallback ajouter;

  /// Ouvre les modules d'un cours ; absent dans les aperçus.
  final void Function(Cours)? ouvrir;

  @override
  Widget build(BuildContext context) {
    final liste = cours;
    return Scaffold(
      body: SafeArea(
        child: liste == null
            ? const SizedBox.shrink()
            : liste.isEmpty
            ? const _Bienvenue()
            : _ListeCours(cours: liste, ouvrir: ouvrir),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: ajouter,
        tooltip: 'Ajouter un cours',
        child: const Icon(Icons.add),
      ),
    );
  }
}

/// Premier lancement : logo, promesse, et invitation à créer un premier cours (US-01 CA-1).
class _Bienvenue extends StatelessWidget {
  const _Bienvenue();

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/images/strata-logo.png', width: 240, semanticLabel: 'Strata'),
            const SizedBox(height: 40),
            Text('Apprendre par étapes', style: textes.headlineMedium, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              'Créez votre premier cours avec le bouton « + ».',
              style: textes.bodyLarge,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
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
              trailing: const Icon(Icons.chevron_right),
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

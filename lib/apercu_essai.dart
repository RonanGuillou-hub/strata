// Écran d'essai pour l'aperçu de widgets de VS Code (Widget Preview).
// Fichier jetable : à supprimer quand T-02 posera les vrais écrans et le thème.
import 'package:material_ui/material_ui.dart';
import 'package:flutter/widget_previews.dart';

// Couleurs de la charte (design system Strata, version 8).
const _marine = Color(0xFF001749);
const _ambre = Color(0xFFFFB000);
const _vertVif = Color(0xFF2BB34A);
const _texte = Color(0xFF333333);
const _grisClair = Color(0xFFF2F2F2);

@Preview(name: 'Accueil (essai)', size: Size(390, 700))
Widget accueilEssai() => const _AccueilEssai();

// Apostrophe typographique ’ : une apostrophe droite dans le nom casse le code généré par l'aperçu (Flutter 3.50.1).
@Preview(name: 'Carte d’un module (essai)', size: Size(390, 140))
Widget carteModuleEssai() => const Padding(
      padding: EdgeInsets.all(16),
      child: _CarteModule(titre: 'Module 2 : prétraitement', etat: 'débloqué', cartes: 30),
    );

class _AccueilEssai extends StatelessWidget {
  const _AccueilEssai();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: _marine,
          foregroundColor: Colors.white,
          title: const Text('Strata'),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Série du jour',
              style: TextStyle(fontSize: 22, color: _marine),
            ),
            const SizedBox(height: 8),
            const Text(
              '20 cartes : 12 cartes à revoir et 8 cartes nouvelles.',
              style: TextStyle(fontSize: 16, color: _texte),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _marine),
              onPressed: () {},
              child: const Text('Commencer la séance'),
            ),
            const SizedBox(height: 24),
            const _CarteModule(titre: 'Module 1 : introduction', etat: 'maîtrisé', cartes: 30),
            const SizedBox(height: 8),
            const _CarteModule(titre: 'Module 2 : prétraitement', etat: 'débloqué', cartes: 30),
            const SizedBox(height: 8),
            const _CarteModule(titre: 'Module 3 : modèles', etat: 'bloqué', cartes: 0),
          ],
        ),
      ),
    );
  }
}

class _CarteModule extends StatelessWidget {
  const _CarteModule({required this.titre, required this.etat, required this.cartes});

  final String titre;
  final String etat;
  final int cartes;

  @override
  Widget build(BuildContext context) {
    final (fond, texte) = switch (etat) {
      'maîtrisé' => (_vertVif, _marine),
      'débloqué' => (_marine, Colors.white),
      _ => (_grisClair, _texte),
    };
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: _grisClair, borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$titre\n$cartes cartes',
              style: const TextStyle(fontSize: 16, color: _texte),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(4)),
            child: Text(etat, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: texte)),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.star, color: _ambre),
        ],
      ),
    );
  }
}

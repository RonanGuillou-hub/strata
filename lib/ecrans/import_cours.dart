// US-86 : l'aperçu d'un cours reçu d'un autre Strata (maquette us-86-partager-un-cours.pdf, écrans 3, 6 et 7) : ce qui
// arrive, puis « Annuler » ou « Importer » ; un fichier refusé le dit, avec quoi faire, et rien n'est ajouté.
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../donnees/echange_cours.dart';
import '../theme/couleurs_strata.dart';
import 'composants_fiche.dart';
import 'fiche_module.dart' show dateEnClair;
import 'titre_barre.dart';

/// Le cours importé, pour le message et la mise en avant dans l'onglet Cours (CA-4).
typedef CoursImporte = ({int id, String nom, int modules, int cartes});

/// « « Python » importé : 6 modules, 180 cartes. »
String annonceImport(CoursImporte c) =>
    '« ${c.nom} » importé : ${c.modules == 1 ? '1 module' : '${c.modules} modules'}, '
    '${c.cartes == 1 ? '1 carte' : '${c.cartes} cartes'}.';

/// L'écran « Importer un cours » ; se ferme sur le cours importé, ou null.
class EcranImportCours extends StatefulWidget {
  const EcranImportCours({super.key, required this.base, required this.nomFichier, required this.octets});
  final Database base;
  final String nomFichier;
  final Uint8List octets;

  @override
  State<EcranImportCours> createState() => _EtatImportCours();
}

class _EtatImportCours extends State<EcranImportCours> {
  CoursRecu? _recu;
  EchangeRefuse? _refus;
  var _occupe = false;

  /// Les modules montrés un par un ; au-delà, « et N autres modules ».
  static const _modulesMontres = 6;

  @override
  void initState() {
    super.initState();
    _lire();
  }

  Future<void> _lire() async {
    try {
      final recu = await lireEchange(widget.base, widget.octets);
      if (mounted) setState(() => _recu = recu);
    } on EchangeRefuse catch (e) {
      if (mounted) setState(() => _refus = e);
    }
  }

  Future<void> _importer() async {
    final recu = _recu!;
    setState(() => _occupe = true);
    try {
      final id = await importerCours(widget.base, recu);
      if (!mounted) return;
      Navigator.of(context)
          .pop<CoursImporte>((id: id, nom: recu.nomFinal, modules: recu.modules.length, cartes: recu.cartes));
    } on DatabaseException {
      // Tout ou rien (CA-6) : la transaction n'a rien laissé.
      if (mounted) {
        setState(() {
          _refus = const EchangeRefuse();
          _occupe = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: CouleursStrata.grisClair,
    appBar: AppBar(
      leading: CloseButton(onPressed: () => Navigator.of(context).pop()),
      title: TitreBarre('Importer un cours', sousTitre: widget.nomFichier),
    ),
    body: switch ((_recu, _refus)) {
      (_, final EchangeRefuse refus) => _Refus(refus),
      (final CoursRecu recu, _) => _Apercu(recu, modulesMontres: _modulesMontres),
      _ => const Center(child: CircularProgressIndicator()),
    },
    bottomNavigationBar: _refus != null
        ? BarreUneAction(
            bouton: FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close),
              label: const Text('Fermer'),
            ),
          )
        : _recu == null
        ? null
        : BarreUneAction(
            bouton: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: _occupe ? null : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                    label: const Text('Annuler'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: _occupe ? null : _importer,
                    icon: const Icon(Icons.download),
                    label: const Text('Importer'),
                  ),
                ),
              ],
            ),
          ),
  );
}

String _modules(int n) => n == 1 ? '1 module' : '$n modules';
String _cartes(int n) => n == 1 ? '1 carte' : '$n cartes';

/// Ce qui arrive (écrans 3 et 6 de la maquette).
class _Apercu extends StatelessWidget {
  const _Apercu(this.recu, {required this.modulesMontres});
  final CoursRecu recu;
  final int modulesMontres;

  @override
  Widget build(BuildContext context) {
    final sorte = recu.deLangue ? 'Cours de langue' : 'Cours de ressources';
    final partage = 'partagé le ${dateEnClair(recu.partage)}';
    final montres = recu.modules.length > modulesMontres
        ? recu.modules.take(modulesMontres - 1).toList()
        : recu.modules;
    final autres = recu.modules.skip(montres.length).toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        CadreFiche(
          child: Semantics(
            container: true,
            excludeSemantics: true,
            label:
                '${recu.nomFinal}, ${sorte.toLowerCase()}, $partage, ${_modules(recu.modules.length)}, '
                '${_cartes(recu.cartes)}',
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    recu.nomFinal,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: CouleursStrata.marine),
                  ),
                  const SizedBox(height: 2),
                  Text('$sorte · $partage', style: const TextStyle(fontSize: 14, color: CouleursStrata.texte)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _Tuile(recu.modules.length, recu.modules.length == 1 ? 'module' : 'modules')),
                      const SizedBox(width: 8),
                      Expanded(child: _Tuile(recu.cartes, recu.cartes == 1 ? 'carte' : 'cartes')),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        if (recu.nomFinal != recu.nom) ...[
          const SizedBox(height: 12),
          _Remarque(
            icone: Icons.copy_all_outlined,
            fond: CouleursStrata.etatAmbre,
            texte:
                'Vous avez déjà un cours « ${recu.nom} ». Celui-ci arrivera à côté, sous le nom « ${recu.nomFinal} » : '
                'rien n’est remplacé.',
          ),
        ],
        const SizedBox(height: 12),
        CadreInfos(
          key: const ValueKey('import-modules'),
          lignes: [
            for (final m in montres) (m.nom, Text(_cartes(m.cartes), style: _discret)),
            if (autres.isNotEmpty)
              (
                'et ${_modules(autres.length).replaceFirst('module', 'autre module')}',
                Text(_cartes(autres.fold(0, (n, m) => n + m.cartes)), style: _discret),
              ),
          ],
        ),
        const SizedBox(height: 16),
        const _Note(
          icone: Icons.check_circle_outline,
          texte: 'Les cartes sont déjà vérifiées : elles sont prêtes à réviser, sans génération.',
        ),
        const SizedBox(height: 10),
        const _Note(
          icone: Icons.info_outline,
          texte:
              'Le texte des cours n’est pas inclus : on ne relit pas la section d’une carte, et un module ne se '
              'régénère pas.',
        ),
      ],
    );
  }

  static const _discret = TextStyle(fontSize: 14, color: CouleursStrata.texte);
}

class _Tuile extends StatelessWidget {
  const _Tuile(this.nombre, this.libelle);
  final int nombre;
  final String libelle;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
    decoration: BoxDecoration(color: CouleursStrata.etatBleu, borderRadius: BorderRadius.circular(8)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$nombre', style: const TextStyle(fontSize: 20, color: CouleursStrata.marine)),
        Text(libelle, style: const TextStyle(fontSize: 13, color: CouleursStrata.marine)),
      ],
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note({required this.icone, required this.texte});
  final IconData icone;
  final String texte;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icone, size: 20, color: CouleursStrata.marine),
      const SizedBox(width: 10),
      Expanded(
        child: Text(texte, style: const TextStyle(fontSize: 14, color: CouleursStrata.texte)),
      ),
    ],
  );
}

class _Remarque extends StatelessWidget {
  const _Remarque({required this.icone, required this.fond, required this.texte});
  final IconData icone;
  final Color fond;
  final String texte;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(10)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icone, size: 20, color: CouleursStrata.marine),
        const SizedBox(width: 10),
        Expanded(
          child: Text(texte, style: const TextStyle(fontSize: 14, color: CouleursStrata.marine)),
        ),
      ],
    ),
  );
}

/// Le fichier refusé (écran 7 de la maquette).
class _Refus extends StatelessWidget {
  const _Refus(this.refus);
  final EchangeRefuse refus;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: CouleursStrata.etatRouge, borderRadius: BorderRadius.circular(10)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline, size: 20, color: CouleursStrata.dangerFonce),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ce fichier ne peut pas être importé.',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CouleursStrata.dangerFonce),
                  ),
                  const SizedBox(height: 2),
                  Text(refus.message, style: const TextStyle(fontSize: 14, color: CouleursStrata.dangerFonce)),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      const _Note(icone: Icons.info_outline, texte: 'Rien n’a été ajouté.'),
    ],
  );
}

import 'package:material_ui/material_ui.dart';

import '../donnees/depot_modules.dart';

/// Écran 3, Module : la fiche d'un module, ouverte depuis la liste des modules du cours.
/// Pour US-02, on y renomme un module en préparation ; ses ressources et ses cartes viendront avec US-03 et suivantes.
class EcranFicheModule extends StatefulWidget {
  const EcranFicheModule({super.key, required this.module, required this.depotModules});

  final Module module;
  final DepotModules depotModules;

  @override
  State<EcranFicheModule> createState() => _EtatFicheModule();
}

class _EtatFicheModule extends State<EcranFicheModule> {
  late final _nom = TextEditingController(text: widget.module.nom);
  String? _erreur;
  bool _enCours = false;

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  bool get _aEnregistrer => _nom.text.trim().isNotEmpty && _nom.text.trim() != widget.module.nom;

  Future<void> _enregistrer() async {
    setState(() => _enCours = true);
    try {
      await widget.depotModules.renommer(widget.module.id, _nom.text);
      if (mounted) Navigator.of(context).pop();
    } on NomDejaPris {
      setState(() {
        _erreur = 'Un module porte déjà ce nom dans ce cours.';
        _enCours = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final module = widget.module;
    final textes = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(module.nom)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: module.modifiable
              ? [
                  TextField(
                    controller: _nom,
                    textCapitalization: TextCapitalization.sentences,
                    // La touche du clavier enregistre le nom (ENF-05). Pas de curseur placé d'office : la fiche
                    // deviendra la page du module (US-03), le clavier ne doit pas s'ouvrir à chaque visite.
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) {
                      if (_aEnregistrer && !_enCours) _enregistrer();
                    },
                    decoration: InputDecoration(labelText: 'Nom du module', errorText: _erreur, errorMaxLines: 2),
                    onChanged: (_) => setState(() => _erreur = null),
                  ),
                  const SizedBox(height: 24),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: _aEnregistrer && !_enCours ? _enregistrer : null,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Enregistrer'),
                    ),
                  ),
                ]
              : [
                  Text(module.nom, style: textes.headlineSmall),
                  const SizedBox(height: 8),
                  Text(
                    module.etatPreparation == EtatPreparation.valide
                        ? 'Module validé : son nom ne change plus.'
                        : 'Module généré : son nom ne change plus.',
                    style: textes.bodyMedium,
                  ),
                ],
        ),
      ),
    );
  }
}

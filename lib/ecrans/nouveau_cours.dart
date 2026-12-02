import 'package:material_ui/material_ui.dart';

import '../donnees/depot_cours.dart';

/// Formulaire « Nouveau cours », ouvert par le « + » de l'accueil (US-01, EF-01).
/// Il se ferme en renvoyant true quand le cours est créé.
class EcranNouveauCours extends StatefulWidget {
  const EcranNouveauCours({super.key, required this.depotCours});

  final DepotCours depotCours;

  @override
  State<EcranNouveauCours> createState() => _EtatNouveauCours();
}

class _EtatNouveauCours extends State<EcranNouveauCours> {
  final _nom = TextEditingController();
  final _description = TextEditingController();
  final _origine = TextEditingController();
  String? _erreurNom;
  bool _enCours = false;

  @override
  void dispose() {
    _nom.dispose();
    _description.dispose();
    _origine.dispose();
    super.dispose();
  }

  bool get _nomRempli => _nom.text.trim().isNotEmpty;

  Future<void> _creer() async {
    setState(() => _enCours = true);
    try {
      await widget.depotCours.creer(nom: _nom.text, description: _description.text, origine: _origine.text);
      if (mounted) Navigator.of(context).pop(true);
    } on NomDejaPris catch (refus) {
      setState(() {
        _erreurNom = refus.archive
            ? 'Un cours archivé porte déjà ce nom : réactivez-le.'
            : 'Un cours porte déjà ce nom. Choisissez-en un autre.';
        _enCours = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nouveau cours')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            TextField(
              controller: _nom,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(labelText: 'Nom du cours', errorText: _erreurNom, errorMaxLines: 2),
              // Le bouton « Créer » se grise ou s'active à chaque frappe ; un message d'erreur s'efface.
              onChanged: (_) => setState(() => _erreurNom = null),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _description,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              minLines: 1,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Description (facultatif)'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _origine,
              textCapitalization: TextCapitalization.sentences,
              // Dernier champ : la touche du clavier crée le cours (ENF-05, saisie sans toucher l'écran).
              textInputAction: TextInputAction.done,
              onSubmitted: (_) {
                if (_nomRempli && !_enCours) _creer();
              },
              decoration: const InputDecoration(
                labelText: 'Origine (facultatif)',
                helperText: 'Organisme, site, livre…',
              ),
            ),
            const SizedBox(height: 32),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: _nomRempli && !_enCours ? _creer : null,
                icon: const Icon(Icons.add),
                label: const Text('Créer'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

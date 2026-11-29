import 'package:material_ui/material_ui.dart';

import '../donnees/depot_cours.dart';
import '../donnees/depot_seances.dart';
import '../theme/couleurs_strata.dart';

/// Écran 5, Séance (maquette de la séance, validée le 29/11/2026) : le cadre posé par US-11. En haut, le bandeau
/// marine (nom du cours, « Carte 1 sur N », barre de la séance) ; la carte et sa question ; en bas, la barre fixe
/// avec « Pause ». Répondre viendra avec US-12 et US-13, la feuille « Faire une pause ? » avec US-15.
/// La série est composée au lancement et n'est jamais recomposée pendant la séance (RG-26).
class EcranSeance extends StatefulWidget {
  const EcranSeance({super.key, required this.cours, required this.serie, required this.depot});

  final Cours cours;
  final SerieDuJour serie;
  final DepotSeances depot;

  @override
  State<EcranSeance> createState() => _EtatSeance();
}

class _EtatSeance extends State<EcranSeance> {
  List<CarteDeSeance>? _cartes;

  @override
  void initState() {
    super.initState();
    widget.depot.cartes(widget.serie).then((cartes) {
      if (mounted) setState(() => _cartes = cartes);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cartes = _cartes;
    final total = widget.serie.taille;
    return Scaffold(
      backgroundColor: CouleursStrata.grisClair,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Bandeau(nomCours: widget.cours.nom, numero: 1, total: total),
          Expanded(
            child: cartes == null
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                    child: _Carte(carte: cartes.first),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        key: const ValueKey('barre-seance'),
        decoration: const BoxDecoration(
          color: CouleursStrata.blanc,
          border: Border(top: BorderSide(color: CouleursStrata.filet)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 76,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.pause),
                    label: const Text('Pause'),
                  ),
                  const Expanded(
                    child: Text(
                      'Répondre arrive avec la prochaine version.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: CouleursStrata.texteSecondaire),
                    ),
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

/// Bandeau marine de la séance : nom du cours, avancement et barre (US-15 CA-1, maquette de la séance).
class _Bandeau extends StatelessWidget {
  const _Bandeau({required this.nomCours, required this.numero, required this.total});
  final String nomCours;
  final int numero;
  final int total;

  @override
  Widget build(BuildContext context) => Material(
    color: CouleursStrata.marine,
    elevation: 4,
    shadowColor: CouleursStrata.marine.withValues(alpha: .4),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(bottom: Radius.circular(20))),
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.school, size: 22, color: CouleursStrata.ambre),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    nomCours,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 22, color: CouleursStrata.blanc),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              label: 'Carte $numero sur $total',
              excludeSemantics: true,
              child: Text.rich(
                TextSpan(
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 20, color: CouleursStrata.blanc),
                  children: [
                    TextSpan(text: 'Carte $numero '),
                    TextSpan(
                      text: 'sur $total',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFFC9D3EE)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 7),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: const SizedBox(height: 8, child: ColoredBox(color: Color(0x33FFFFFF))),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Carte extends StatelessWidget {
  const _Carte({required this.carte});
  final CarteDeSeance carte;

  @override
  Widget build(BuildContext context) => Material(
    color: CouleursStrata.blanc,
    elevation: 1,
    shadowColor: CouleursStrata.marine.withValues(alpha: .3),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: CouleursStrata.filet),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(color: CouleursStrata.etatGris, borderRadius: BorderRadius.circular(4)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(carte.qcm ? Icons.checklist : Icons.short_text, size: 17, color: CouleursStrata.marine),
                const SizedBox(width: 6),
                Text(
                  carte.qcm ? 'QCM' : 'Question ouverte',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: CouleursStrata.marine),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            carte.question,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontSize: 18, height: 1.33, color: CouleursStrata.marine),
          ),
        ],
      ),
    ),
  );
}

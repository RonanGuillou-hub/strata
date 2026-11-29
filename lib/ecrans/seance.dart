import 'package:material_ui/material_ui.dart';

import '../donnees/depot_cours.dart';
import '../donnees/depot_seances.dart';
import '../regles/serie_du_jour.dart' show debutDuJour;
import '../theme/couleurs_strata.dart';
import 'carte_du_jour.dart' show vertBarre;
import 'composants_carte.dart';
import 'notification.dart';

/// Écran 5, Séance (maquette de la séance, validée le 29/11/2026). En haut, le bandeau marine : nom du cours,
/// « Carte N sur M » et la barre de la séance (justes en vert, fausses en ambre). Au milieu, la carte, avec les
/// composants de la vérification (US-12 CA-6). En bas, la barre fixe : « Pause » et le geste suivant.
/// US-12 : répondre à un QCM. La question ouverte viendra avec US-13, la feuille « Faire une pause ? » et la fin de
/// séance sur la carte du jour avec US-15. La série est composée au lancement et ne change plus (RG-26).
class EcranSeance extends StatefulWidget {
  const EcranSeance({super.key, required this.cours, required this.serie, required this.depot, required this.seanceId});

  final Cours cours;
  final SerieDuJour serie;
  final DepotSeances depot;

  /// La séance, créée à l'appui sur « Réviser ».
  final int seanceId;

  @override
  State<EcranSeance> createState() => _EtatSeance();
}

class _EtatSeance extends State<EcranSeance> {
  List<CarteDeSeance>? _cartes;
  var _index = 0;
  var _justes = 0;
  var _fausses = 0;

  /// La proposition choisie pour la carte affichée ; null tant qu'on n'a pas répondu.
  String? _choix;
  var _enregistrement = false;
  var _sectionOuverte = false;
  late DateTime _debutCarte;
  final _cleSection = GlobalKey();

  @override
  void initState() {
    super.initState();
    _debutCarte = widget.depot.maintenant;
    widget.depot.cartes(widget.serie).then((cartes) {
      if (mounted) setState(() => _cartes = cartes);
    });
  }

  CarteDeSeance get _carte => _cartes![_index];

  /// Un seul appui répond, sans « Valider » (US-12 CA-6) ; la révision est enregistrée aussitôt (CA-2, CA-3).
  Future<void> _repondre(String proposition) async {
    if (_choix != null || _enregistrement) return;
    setState(() {
      _choix = proposition;
      _enregistrement = true;
    });
    final verdict = await widget.depot.repondreQcm(
      seanceId: widget.seanceId,
      carte: _carte,
      choix: proposition,
      duree: widget.depot.maintenant.difference(_debutCarte),
    );
    if (!mounted) return;
    setState(() {
      _enregistrement = false;
      verdict.juste ? _justes++ : _fausses++;
    });
    // Le verdict passe dans la notification habituelle de l'application (maquette de la séance, version 5).
    signaler(
      context,
      verdict.juste
          ? 'Juste : elle reviendra ${_quand(verdict.echeance)}.'
          : 'Fausse : elle reviendra à la prochaine séance.',
      nature: verdict.juste ? NatureNotification.confirmation : NatureNotification.avertissement,
      icone: verdict.juste ? null : Icons.replay,
    );
  }

  /// « demain », « dans 4 jours » : une carte révisée aujourd'hui revient au plus tôt demain (décision du 29/11).
  String _quand(DateTime echeance) {
    final jours = debutDuJour(echeance).difference(debutDuJour(widget.depot.maintenant)).inDays;
    return jours <= 1 ? 'demain' : 'dans $jours jours';
  }

  void _suivante() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (_index + 1 >= _cartes!.length) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _index++;
      _choix = null;
      _sectionOuverte = false;
      _debutCarte = widget.depot.maintenant;
    });
  }

  void _pause() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.of(context).pop();
  }

  /// Déplier la section la fait venir en haut de l'écran, comme à la vérification (US-07 CA-12).
  void _basculerSection() {
    setState(() => _sectionOuverte = !_sectionOuverte);
    if (!_sectionOuverte) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final contexte = _cleSection.currentContext;
      if (contexte != null && contexte.mounted) {
        Scrollable.ensureVisible(contexte, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cartes = _cartes;
    final repondu = _choix != null && !_enregistrement;
    return Scaffold(
      backgroundColor: CouleursStrata.grisClair,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Bandeau(
            nomCours: widget.cours.nom,
            numero: _index + 1,
            total: widget.serie.taille,
            justes: _justes,
            fausses: _fausses,
          ),
          Expanded(
            child: cartes == null
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    key: ValueKey('defilement-${_carte.id}'),
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _VueCarte(carte: _carte, choix: _choix, repondu: repondu, repondre: _repondre),
                        if (repondu && _carte.section != null) ...[
                          const SizedBox(height: 10),
                          VueSection(
                            key: _cleSection,
                            section: _carte.section!,
                            ouverte: _sectionOuverte,
                            basculer: _basculerSection,
                          ),
                        ],
                      ],
                    ),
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
                    onPressed: _pause,
                    icon: const Icon(Icons.pause),
                    label: const Text('Pause'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: cartes != null && (repondu || !_carte.qcm)
                        ? FilledButton.icon(
                            style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                            onPressed: _suivante,
                            icon: const Icon(Icons.arrow_forward),
                            label: const Text('Suivante'),
                          )
                        : const Text(
                            'Touchez une proposition.',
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

/// Bandeau marine de la séance : nom du cours, avancement et barre de la séance (US-15 CA-1, maquette).
class _Bandeau extends StatelessWidget {
  const _Bandeau({
    required this.nomCours,
    required this.numero,
    required this.total,
    required this.justes,
    required this.fausses,
  });
  final String nomCours;
  final int numero;
  final int total;
  final int justes;
  final int fausses;

  @override
  Widget build(BuildContext context) {
    final restantes = total - justes - fausses;
    return Material(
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
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontSize: 22, color: CouleursStrata.blanc),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Semantics(
                    liveRegion: true,
                    label: 'Carte $numero sur $total',
                    excludeSemantics: true,
                    child: Text.rich(
                      TextSpan(
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontSize: 20, color: CouleursStrata.blanc),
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
                  const SizedBox(width: 12),
                  Expanded(
                    child: justes + fausses == 0
                        ? const SizedBox.shrink()
                        : Text(
                            '$justes ${justes > 1 ? 'justes' : 'juste'} · $fausses ${fausses > 1 ? 'fausses' : 'fausse'}',
                            textAlign: TextAlign.right,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, color: Color(0xFFC9D3EE)),
                          ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  height: 8,
                  child: Row(
                    children: [
                      if (justes > 0)
                        Expanded(
                          flex: justes,
                          child: const ColoredBox(color: vertBarre),
                        ),
                      if (justes > 0 && fausses + restantes > 0) const SizedBox(width: 2),
                      if (fausses > 0)
                        Expanded(
                          flex: fausses,
                          child: const ColoredBox(color: CouleursStrata.ambre),
                        ),
                      if (fausses > 0 && restantes > 0) const SizedBox(width: 2),
                      if (restantes > 0)
                        Expanded(
                          flex: restantes,
                          child: const ColoredBox(color: Color(0x33FFFFFF)),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// La carte de la séance, avec les composants de la vérification : étiquettes de type et de palier, question,
/// propositions ; après la réponse, la correction et « En savoir plus » (US-12 CA-6 à CA-8, US-23 CA-1 à CA-3).
class _VueCarte extends StatelessWidget {
  const _VueCarte({required this.carte, required this.choix, required this.repondu, required this.repondre});
  final CarteDeSeance carte;
  final String? choix;
  final bool repondu;
  final ValueChanged<String> repondre;

  @override
  Widget build(BuildContext context) {
    final (iconePalier, palier, _) = paliersCarte[carte.palier]!;
    return Material(
      key: const ValueKey('carte-seance'),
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
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                EtiquetteCarte(
                  icone: carte.qcm ? Icons.checklist : Icons.short_text,
                  libelle: carte.qcm ? 'QCM' : 'Question ouverte',
                  fond: CouleursStrata.etatGris,
                ),
                Semantics(
                  label: 'Palier : $palier',
                  excludeSemantics: true,
                  child: EtiquetteCarte(icone: iconePalier, libelle: palier, fond: CouleursStrata.etatBleu),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (carte.section case final section?) ...[
              LigneContexte(module: carte.module, section: section),
              const SizedBox(height: 6),
            ],
            Text(
              carte.question,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontSize: 18, height: 1.33, color: CouleursStrata.marine),
            ),
            const SizedBox(height: 12),
            if (carte.qcm) ...[
              const RubriqueCarte('Propositions'),
              for (final p in carte.propositions) _proposition(p),
            ] else ...[
              const RubriqueCarte('Réponse'),
              const Text(
                'Répondre à une question ouverte arrive avec la prochaine version : « Suivante » la passe.',
                style: TextStyle(fontSize: 14, color: CouleursStrata.texteSecondaire),
              ),
            ],
            if (repondu && carte.eclaircissement.isNotEmpty) ...[
              const SizedBox(height: 12),
              const RubriqueCarte('En savoir plus'),
              TexteAvecCode(eclaircissement(carte.eclaircissement)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _proposition(String p) {
    if (choix == null) return PropositionQcm(texte: p, toucher: () => repondre(p));
    if (p == carte.reponse) {
      return PropositionQcm(
        texte: p,
        etat: EtatProposition.juste,
        mention: p == choix ? 'Bonne réponse · votre réponse' : 'Bonne réponse',
      );
    }
    return PropositionQcm(texte: p, etat: p == choix ? EtatProposition.fausse : EtatProposition.neutre);
  }
}

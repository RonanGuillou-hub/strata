import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../donnees/cle_acces.dart';

import 'package:flutter/services.dart' show FilteringTextInputFormatter;

import '../configuration.dart';
import '../donnees/depot_parametres.dart';
import '../theme/couleurs_strata.dart';
import '../theme/theme_strata.dart';
import 'notification.dart';

/// Écran 8, Paramètres : la clé d'accès au service d'IA, masquée, et sa vérification (US-21, EF-25, EF-27) ;
/// le plafond de cartes par module (US-22, EF-26). Maquette validée le 25 novembre 2026 (version 7) : un cadre par
/// réglage, sans bouton ; un appui ouvre le cadre, un seul à la fois, et fait apparaître ses boutons, sans texte.
class EcranParametres extends StatefulWidget {
  const EcranParametres({super.key, required this.depotCle, required this.depotParametres});

  final DepotCle depotCle;
  final DepotParametres depotParametres;

  @override
  State<EcranParametres> createState() => _EtatParametres();
}

class _EtatParametres extends State<EcranParametres> {
  final _saisie = TextEditingController();
  bool _charge = false;
  CleEnregistree? _cle;
  int _plafond = 0;

  /// Vrai quand le cadre de la clé est ouvert pour la remplacer.
  bool _ouvert = false;
  bool _masquer = true;
  bool _enCours = false;
  String? _erreur;

  /// Cadre du plafond ouvert, sa saisie et son erreur (US-22).
  final _plafondSaisie = TextEditingController();
  bool _plafondOuvert = false;
  String? _erreurPlafond;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    var cle = await widget.depotCle.lire();
    final plafond = await widget.depotParametres.plafondCartes();
    if (!mounted) return;
    setState(() => (_cle = cle, _plafond = plafond, _charge = true));
    // Une clé enregistrée sans connexion est vérifiée de nouveau à chaque ouverture (US-21 CA-4).
    if (cle != null && cle.etat == EtatCle.nonVerifiee) {
      cle = await widget.depotCle.verifier();
      if (mounted) setState(() => _cle = cle);
    }
  }

  @override
  void dispose() {
    _saisie.dispose();
    _plafondSaisie.dispose();
    super.dispose();
  }

  Future<void> _enregistrer() async {
    setState(() => (_enCours = true, _erreur = null));
    try {
      final cle = await widget.depotCle.enregistrer(_saisie.text);
      if (!mounted) return;
      setState(() => (_cle = cle, _ouvert = false, _enCours = false, _masquer = true));
      _saisie.clear();
      if (cle.etat == EtatCle.verifiee) {
        signaler(context, 'Clé vérifiée et enregistrée.');
      } else {
        signaler(
          context,
          'Pas de connexion : clé enregistrée sans vérification. Elle sera vérifiée à la prochaine ouverture.',
          nature: NatureNotification.avertissement,
          icone: Icons.wifi_off,
        );
      }
    } on CleRefusee catch (refus) {
      _refuser('$refus');
    } on CleNonReconnue catch (refus) {
      _refuser('$refus');
    } on CleVide catch (vide) {
      setState(() => (_erreur = '$vide', _enCours = false));
    }
  }

  /// Clé refusée ou non reconnue : message sous le champ, l'ancienne clé reste (US-21 CA-3).
  void _refuser(String motif) {
    final actuelle = _cle == null ? '' : ' Votre clé actuelle (•••• ${_cle!.derniers}) reste en place.';
    setState(() => (_erreur = '$motif$actuelle', _enCours = false));
  }

  void _annuler() {
    _saisie.clear();
    setState(() => (_ouvert = false, _erreur = null, _masquer = true));
  }

  void _ouvrirPlafond() {
    _plafondSaisie.text = '$_plafond';
    setState(() => (_plafondOuvert = true, _erreurPlafond = null));
  }

  /// « − » ou « + » : un de moins ou de plus, sans sortir de 5 à 100.
  void _changerPlafond(int ecart) {
    final actuel = int.tryParse(_plafondSaisie.text) ?? _plafond;
    _plafondSaisie.text = '${(actuel + ecart).clamp(plafondCartesMin, plafondCartesMax)}';
    setState(() => _erreurPlafond = null);
  }

  Future<void> _enregistrerPlafond() async {
    final valeur = int.tryParse(_plafondSaisie.text);
    try {
      if (valeur == null) throw const PlafondHorsBornes();
      await widget.depotParametres.reglerPlafond(valeur);
      if (!mounted) return;
      setState(() => (_plafond = valeur, _plafondOuvert = false));
      signaler(context, 'Plafond enregistré : $valeur cartes par module.');
    } on PlafondHorsBornes catch (refus) {
      setState(() => _erreurPlafond = '$refus');
    }
  }

  @override
  Widget build(BuildContext context) => VueParametres(
    charge: _charge,
    cle: _cle,
    plafond: _plafond,
    cleOuverte: _cle == null || _ouvert,
    cleActive: _ouvert,
    plafondOuvert: _plafondOuvert,
    plafondSaisie: _plafondSaisie,
    erreurPlafond: _erreurPlafond,
    ouvrirPlafond: _ouvrirPlafond,
    changerPlafond: _changerPlafond,
    plafondSaisieChangee: () => setState(() => _erreurPlafond = null),
    enregistrerPlafond: _enregistrerPlafond,
    annulerPlafond: () => setState(() => (_plafondOuvert = false, _erreurPlafond = null)),
    controleur: _saisie,
    masquer: _masquer,
    enCours: _enCours,
    erreur: _erreur,
    ouvrirCle: () => setState(() => _ouvert = true),
    basculerMasque: () => setState(() => _masquer = !_masquer),
    saisieChangee: () => setState(() => _erreur = null),
    enregistrer: _enregistrer,
    annuler: _annuler,
  );
}

/// Ce que montre l'écran, sans accès au coffre ni à la base (sert aussi aux aperçus).
class VueParametres extends StatelessWidget {
  const VueParametres({
    super.key,
    required this.charge,
    required this.cle,
    required this.plafond,
    required this.cleOuverte,
    this.cleActive = false,
    this.plafondOuvert = false,
    this.plafondSaisie,
    this.erreurPlafond,
    this.ouvrirPlafond,
    this.changerPlafond,
    this.plafondSaisieChangee,
    this.enregistrerPlafond,
    this.annulerPlafond,
    required this.controleur,
    required this.masquer,
    required this.enCours,
    required this.erreur,
    required this.ouvrirCle,
    required this.basculerMasque,
    required this.saisieChangee,
    required this.enregistrer,
    required this.annuler,
  });

  final bool charge;
  final CleEnregistree? cle;
  final int plafond;

  /// Vrai : le cadre de la clé est ouvert sur le champ de saisie (d'office sans clé, ou par un appui).
  final bool cleOuverte;

  /// Vrai : le cadre de la clé a été ouvert par un appui pour la remplacer.
  final bool cleActive;

  /// Plafond (US-22) : cadre ouvert, saisie, erreur et actions.
  final bool plafondOuvert;
  final TextEditingController? plafondSaisie;
  final String? erreurPlafond;
  final VoidCallback? ouvrirPlafond;
  final void Function(int ecart)? changerPlafond;
  final VoidCallback? plafondSaisieChangee;
  final VoidCallback? enregistrerPlafond;
  final VoidCallback? annulerPlafond;
  final TextEditingController controleur;
  final bool masquer;
  final bool enCours;
  final String? erreur;
  final VoidCallback ouvrirCle;
  final VoidCallback basculerMasque;
  final VoidCallback saisieChangee;
  final VoidCallback enregistrer;
  final VoidCallback annuler;

  @override
  Widget build(BuildContext context) {
    final cleActuelle = cle;
    return Scaffold(
      appBar: AppBar(title: const Text('Paramètres')),
      body: !charge
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                const _Section('Clé d’accès au service d’IA'),
                // Un seul cadre ouvert à la fois : l'autre est estompé et ne réagit pas (US-22 CA-5).
                _Estompe(
                  actif: plafondOuvert,
                  child: cleOuverte
                      ? CadreReglage(key: const ValueKey('cadre-cle'), ouvert: true, child: _saisieCle(context))
                      : CadreReglage(
                          key: const ValueKey('cadre-cle'),
                          ouvrir: ouvrirCle,
                          child: CleEnLecture(cle: cleActuelle!),
                        ),
                ),
                const _Section('Génération des cartes'),
                _Estompe(
                  actif: cleActive,
                  child: plafondOuvert
                      ? CadreReglage(key: const ValueKey('cadre-plafond'), ouvert: true, child: _saisiePlafond(context))
                      : CadreReglage(
                          key: const ValueKey('cadre-plafond'),
                          ouvrir: ouvrirPlafond,
                          child: _Plafond(plafond: plafond),
                        ),
                ),
              ],
            ),
    );
  }

  Widget _saisieCle(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final cleActuelle = cle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          cleActuelle == null ? 'Ajouter votre clé' : 'Remplacer la clé •••• ${cleActuelle.derniers}',
          style: textes.titleMedium?.copyWith(color: CouleursStrata.marine),
        ),
        const SizedBox(height: 6),
        Text(
          cleActuelle == null
              ? 'Vérifiée auprès du service avant d’être enregistrée. Services reconnus : Claude (clé « sk-ant-… »), Mistral (clé « mstrl_… »). '
                    'Elle sert seulement à générer les cartes : vérifier les cartes et réviser marchent sans elle.'
              : 'Vérifiée auprès du service avant d’être enregistrée. Services reconnus : Claude (clé « sk-ant-… »), Mistral (clé « mstrl_… »).',
          style: textes.bodySmall,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: InkWell(
            onTap: () => _aide(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Où trouver ma clé ?',
                style: textes.bodyMedium?.copyWith(
                  color: CouleursStrata.marine,
                  decoration: TextDecoration.underline,
                  decorationColor: CouleursStrata.marine,
                ),
              ),
            ),
          ),
        ),
        TextField(
          controller: controleur,
          // Ouvert d'un appui : le curseur va dans le champ (remarque de l'utilisateur, 25/11). Sans clé, le cadre est
          // ouvert d'office : pas de clavier imposé dès l'arrivée sur l'écran.
          autofocus: cleActuelle != null,
          // La touche du clavier enregistre la clé (ENF-05).
          textInputAction: TextInputAction.done,
          onSubmitted: enCours ? null : (_) => enregistrer(),
          obscureText: masquer,
          autocorrect: false,
          enableSuggestions: false,
          style: const TextStyle(fontFamily: 'monospace'),
          decoration: InputDecoration(
            hintText: 'Collez votre clé d’API IA',
            errorText: erreur,
            errorMaxLines: 3,
            suffixIcon: IconButton(
              tooltip: masquer ? 'Afficher la clé' : 'Masquer la clé',
              icon: Icon(masquer ? Icons.visibility_off_outlined : Icons.visibility_outlined),
              onPressed: basculerMasque,
            ),
          ),
          onChanged: (_) => saisieChangee(),
        ),
        const SizedBox(height: 14),
        BoutonsReglage(annuler: cleActuelle == null ? null : annuler, enregistrer: enregistrer, enCours: enCours),
      ],
    );
  }

  /// Le cadre du plafond ouvert : « − », champ et « + », de 5 à 100 (US-22).
  Widget _saisiePlafond(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final saisie = plafondSaisie!;
    final valeur = int.tryParse(saisie.text);
    final erreur = erreurPlafond;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Plafond de cartes par module', style: textes.titleMedium?.copyWith(color: CouleursStrata.marine)),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.outlined(
              tooltip: 'Moins',
              style: _styleContour,
              onPressed: valeur != null && valeur <= plafondCartesMin ? null : () => changerPlafond!(-1),
              icon: const Icon(Icons.remove),
            ),
            const SizedBox(width: 16),
            SizedBox(
              width: 80,
              child: TextField(
                controller: saisie,
                autofocus: true,
                keyboardType: TextInputType.number,
                // La touche du clavier enregistre le plafond (ENF-05).
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => enregistrerPlafond!(),
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: 3,
                textAlign: TextAlign.center,
                style: textes.headlineSmall?.copyWith(
                  color: erreur == null ? CouleursStrata.marine : CouleursStrata.danger,
                ),
                decoration: const InputDecoration(counterText: ''),
                onChanged: (_) => plafondSaisieChangee!(),
              ),
            ),
            const SizedBox(width: 16),
            IconButton.outlined(
              tooltip: 'Plus',
              style: _styleContour,
              onPressed: valeur != null && valeur >= plafondCartesMax ? null : () => changerPlafond!(1),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          erreur ?? 'De $plafondCartesMin à $plafondCartesMax. Les modules déjà générés gardent leurs cartes.',
          textAlign: TextAlign.center,
          style: textes.bodySmall?.copyWith(color: erreur == null ? CouleursStrata.gris : CouleursStrata.danger),
        ),
        const SizedBox(height: 14),
        BoutonsReglage(annuler: annulerPlafond, enregistrer: enregistrerPlafond!, enCours: false),
      ],
    );
  }

  /// « Où trouver ma clé ? » : où créer une clé chez chaque service reconnu.
  void _aide(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      final textes = Theme.of(context).textTheme;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Où trouver ma clé ?', style: textes.titleLarge),
              const SizedBox(height: 12),
              Text(
                'Claude : sur console.anthropic.com, rubrique « API Keys », bouton « Create Key ». '
                'La clé commence par « sk-ant- ».',
                style: textes.bodyMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Mistral : sur console.mistral.ai, rubrique « API Keys », bouton « Create new key ». '
                'La clé commence par « mstrl_ ».',
                style: textes.bodyMedium,
              ),
              const SizedBox(height: 8),
              Text('Copiez la clé dès sa création : le service ne la montre qu’une fois.', style: textes.bodySmall),
            ],
          ),
        ),
      );
    },
  );
}

/// Titre d'une section de réglages, couleur du texte.
class _Section extends StatelessWidget {
  const _Section(this.titre);

  final String titre;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
    // Couleur du texte : le gris n'atteint que 3,95:1 à cette taille (grille d'ergonomie, design system version 13).
    child: Text(titre, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: CouleursStrata.texte)),
  );
}

/// Le cadre d'un réglage : filet gris en lecture, marine quand il est ouvert. [ouvrir] présent : un crayon le signale,
/// et un appui l'ouvre.
class CadreReglage extends StatelessWidget {
  const CadreReglage({super.key, required this.child, this.ouvrir, this.ouvert = false});

  final Widget child;
  final VoidCallback? ouvrir;
  final bool ouvert;

  @override
  Widget build(BuildContext context) {
    final forme = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: ouvert
          ? const BorderSide(color: CouleursStrata.marine, width: 2)
          : const BorderSide(color: CouleursStrata.filet),
    );
    return Material(
      shape: forme,
      color: CouleursStrata.blanc,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: ouvrir,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: ouvrir == null
              ? child
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: child),
                    const Icon(Icons.edit_outlined, size: 20, color: CouleursStrata.gris, semanticLabel: 'Modifier'),
                  ],
                ),
        ),
      ),
    );
  }
}

/// La clé enregistrée, en lecture : fournisseur, clé masquée, état de la vérification.
class CleEnLecture extends StatelessWidget {
  const CleEnLecture({super.key, required this.cle});

  final CleEnregistree cle;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final origine = 'reconnu d’après la clé (${cle.fournisseur.prefixe}…)';
    final date = cle.verifieeLe;
    final (texte, icone, fond, encre) = switch (cle.etat) {
      EtatCle.verifiee => (
        'Vérifiée le ${_deuxChiffres(date!.day)}/${_deuxChiffres(date.month)}',
        Icons.check_circle_outline,
        CouleursStrata.vertVif,
        CouleursStrata.blanc,
      ),
      EtatCle.nonVerifiee => (
        'Non vérifiée : pas de connexion',
        Icons.wifi_off,
        CouleursStrata.ambre,
        CouleursStrata.marine,
      ),
      EtatCle.refusee => ('Refusée par le service', Icons.block, CouleursStrata.danger, CouleursStrata.blanc),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.key, size: 18, color: CouleursStrata.marine),
            const SizedBox(width: 6),
            Text(cle.fournisseur.nom, style: textes.titleMedium?.copyWith(color: CouleursStrata.marine)),
          ],
        ),
        Text(origine, style: textes.bodySmall?.copyWith(color: CouleursStrata.gris)),
        const SizedBox(height: 12),
        Text(cle.masquee, style: const TextStyle(fontFamily: 'monospace', fontSize: 18, letterSpacing: 2)),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(12)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icone, size: 15, color: encre),
              const SizedBox(width: 5),
              Text(texte, style: textes.bodySmall?.copyWith(color: encre)),
            ],
          ),
        ),
        if (cle.etat == EtatCle.nonVerifiee) ...[
          const SizedBox(height: 8),
          Text('Vérifiée de nouveau à chaque ouverture de cet écran.', style: textes.bodySmall),
        ],
      ],
    );
  }
}

/// Le plafond de cartes par module, en lecture seule (le régler viendra avec US-22).
class _Plafond extends StatelessWidget {
  const _Plafond({required this.plafond});

  final int plafond;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Plafond de cartes par module',
                style: textes.titleMedium?.copyWith(color: CouleursStrata.marine),
              ),
            ),
            Text('$plafond', style: textes.headlineSmall?.copyWith(color: CouleursStrata.marine)),
          ],
        ),
        Text(
          'Nombre maximal de cartes générées pour un module.',
          style: textes.bodySmall?.copyWith(color: CouleursStrata.gris),
        ),
      ],
    );
  }
}

/// Style des boutons à contour des cadres de réglages : contour et icône marine.
final _styleContour = IconButton.styleFrom(
  foregroundColor: CouleursStrata.marine,
  side: const BorderSide(color: CouleursStrata.marine, width: 1.5),
);

/// Les boutons d'un cadre de réglage ouvert, sans texte (décision de l'utilisateur, 25/11) : croix à contour pour
/// annuler, coche pleine marine pour enregistrer ; leur nom est dans l'info-bulle et pour les lecteurs d'écran.
class BoutonsReglage extends StatelessWidget {
  const BoutonsReglage({super.key, required this.annuler, required this.enregistrer, required this.enCours});

  /// Absent : rien à annuler (aucune clé encore).
  final VoidCallback? annuler;
  final VoidCallback enregistrer;
  final bool enCours;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.end,
    children: [
      if (annuler != null) ...[
        IconButton.outlined(
          tooltip: 'Annuler',
          style: _styleContour,
          onPressed: enCours ? null : annuler,
          icon: const Icon(Icons.close),
        ),
        const SizedBox(width: 12),
      ],
      IconButton.filled(
        tooltip: 'Enregistrer',
        style: IconButton.styleFrom(backgroundColor: CouleursStrata.marine, foregroundColor: CouleursStrata.blanc),
        onPressed: enCours ? null : enregistrer,
        icon: const Icon(Icons.check),
      ),
    ],
  );
}

/// Estompe un cadre de réglage et le rend inerte pendant qu'un autre est ouvert.
class _Estompe extends StatelessWidget {
  const _Estompe({required this.actif, required this.child});

  final bool actif;
  final Widget child;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: actif ? 0.5 : 1,
    child: IgnorePointer(ignoring: actif, child: child),
  );
}

String _deuxChiffres(int n) => n.toString().padLeft(2, '0');

/// Aperçus de l'écran dans VS Code (Widget Preview).
@Preview(name: 'Paramètres, sans clé', size: Size(390, 700))
Widget apercuParametresSansCle() => _apercu(null);

@Preview(name: 'Paramètres, clé vérifiée', size: Size(390, 700))
Widget apercuParametresVerifiee() => _apercu(
  CleEnregistree(
    fournisseur: Fournisseur.mistral,
    derniers: 'AB12',
    etat: EtatCle.verifiee,
    verifieeLe: DateTime(2026, 11, 25),
  ),
);

@Preview(name: 'Paramètres, sans connexion', size: Size(390, 700))
Widget apercuParametresNonVerifiee() =>
    _apercu(const CleEnregistree(fournisseur: Fournisseur.claude, derniers: 'CD34', etat: EtatCle.nonVerifiee));

Widget _apercu(CleEnregistree? cle) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: themeStrata(),
  home: VueParametres(
    charge: true,
    cle: cle,
    plafond: 30,
    cleOuverte: cle == null,
    controleur: TextEditingController(),
    masquer: true,
    enCours: false,
    erreur: null,
    ouvrirCle: () {},
    basculerMasque: () {},
    saisieChangee: () {},
    enregistrer: () {},
    annuler: () {},
  ),
);

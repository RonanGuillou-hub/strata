// La réponse tapée d'un exercice de mot (US-53, maquette commune d'US-53 et US-54, variante A) : le champ dans la phrase
// à trous, la dictée, puis la correction.
import 'package:material_ui/material_ui.dart';

import '../donnees/depot_seances.dart' show CarteDeSeance;
import '../regles/exercices_mot.dart';
import '../theme/couleurs_strata.dart';
import 'entrainement_lecture.dart' show MicroEntrainement, ResultatEntrainement;
import 'composants_carte.dart';

TextStyle get _police => TextStyle(fontSize: 18, height: 1.5, color: CouleursStrata.texte);

/// Le haut-parleur des cartes (US-52) : sans libellé, « Écouter » pour le lecteur d'écran. Avec le [texte] lu, et en
/// séance d'un cours de langue, le micro d'entraînement suit à sa droite (US-96 CA-1).
class HautParleur extends StatelessWidget {
  const HautParleur({super.key, required this.ecouter, this.libelle = 'Écouter', this.texte});
  final VoidCallback ecouter;
  final String libelle;
  final String? texte;

  @override
  Widget build(BuildContext context) {
    final bouton = IconButton(
      tooltip: libelle,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: ecouter,
      icon: Icon(Icons.volume_up, color: CouleursStrata.marine),
    );
    final t = texte;
    if (t == null) return bouton;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        bouton,
        MicroEntrainement(texte: t),
      ],
    );
  }
}

/// La [phrase] de la [carte], sa réponse en vert à la place du trou : soulignée, ou suivie d'une coche. La même à la
/// correction et à la vérification.
TextSpan phraseCompletee(CarteDeSeance carte, {required String phrase, required bool souligner}) {
  final morceaux = phrase.split(trou);
  return TextSpan(
    style: _police,
    children: [
      TextSpan(text: morceaux.first),
      TextSpan(
        text: carte.reponse,
        style: TextStyle(
          color: CouleursStrata.vertTexte,
          fontWeight: FontWeight.w700,
          decoration: souligner ? TextDecoration.underline : null,
        ),
      ),
      if (!souligner)
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: EdgeInsets.only(left: 4),
            child: Icon(Icons.check_circle, size: 20, color: CouleursStrata.vertFonce),
          ),
        ),
      TextSpan(text: morceaux.last),
    ],
  );
}

/// Ce qui suit la question d'une carte à réponse tapée : le champ, puis la correction une fois la réponse jugée.
class ZoneReponseTapee extends StatelessWidget {
  const ZoneReponseTapee({
    super.key,
    required this.carte,
    required this.saisie,
    required this.juste,
    this.controleur,
    this.foyer,
    this.verifier,
    this.ecouter,
    this.compterJuste,
  });
  final CarteDeSeance carte;

  /// La réponse tapée, une fois jugée, et son jugement ; null avant.
  final String? saisie;
  final bool? juste;

  /// Le texte en cours de frappe, et « Vérifier » par la touche ✓ du clavier ; null en lecture (séance revue).
  final TextEditingController? controleur;
  final FocusNode? foyer;
  final VoidCallback? verifier;
  final ValueChanged<String>? ecouter;

  /// « Compter juste » (CA-4) ; null si la réponse ne se rattrape pas, ou plus.
  final VoidCallback? compterJuste;

  @override
  Widget build(BuildContext context) {
    final ecoute = ecouter == null ? null : () => ecouter!(carte.texteComplet);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (saisie case final s?)
          ..._correction(s, ecoute)
        else if (carte.dictee) ...[
          Center(
            child: GrandBoutonRond(
              icone: Icons.volume_up,
              libelle: ecoute == null ? 'Pas de voix' : 'Réécouter',
              action: ecoute,
            ),
          ),
          const SizedBox(height: 12),
          _champ(libelle: 'Phrase entendue'),
        ] else ...[
          const RubriqueCarte('Réponse'),
          _phraseACompleter(),
        ],
      ],
    );
  }

  /// La phrase, son champ à la place du mot (CA-1) ; le lecteur d'écran lit le champ avec toute la phrase (CA-7).
  Widget _phraseACompleter() {
    final morceaux = carte.phrase!.split(trou);
    return Text.rich(
      TextSpan(
        style: _police,
        children: [
          TextSpan(text: morceaux.first),
          WidgetSpan(
            // Sur la ligne d'écriture de la phrase.
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 90, maxWidth: 240),
              child: IntrinsicWidth(child: _champ(libelle: carte.phrase!.replaceFirst(trou, 'mot manquant'))),
            ),
          ),
          TextSpan(text: morceaux.last),
        ],
      ),
    );
  }

  Widget _champ({required String libelle}) {
    // Un simple trait sous la réponse : un cadre prenait trop de place dans la phrase (essai du 10/12).
    final bord = UnderlineInputBorder(borderSide: BorderSide(color: CouleursStrata.marine, width: 1.5));
    return Semantics(
      label: libelle,
      child: TextField(
        key: ValueKey('reponse-${carte.id}'),
        controller: controleur,
        focusNode: foyer,
        autofocus: true,
        // Le clavier ne doit ni souffler ni corriger la réponse.
        autocorrect: false,
        enableSuggestions: false,
        smartQuotesType: SmartQuotesType.disabled,
        smartDashesType: SmartDashesType.disabled,
        keyboardType: TextInputType.text,
        textCapitalization: carte.dictee ? TextCapitalization.sentences : TextCapitalization.none,
        textInputAction: TextInputAction.done,
        // Garder le clavier si la réponse est vide : « Vérifier » n'a rien fait.
        onEditingComplete: verifier,
        minLines: 1,
        maxLines: carte.dictee ? 3 : 1,
        style: _police.copyWith(height: 1.3),
        decoration: InputDecoration(
          isDense: true,
          filled: false,
          contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          enabledBorder: bord,
          focusedBorder: bord.copyWith(borderSide: BorderSide(color: CouleursStrata.marine, width: 2)),
        ),
      ),
    );
  }

  List<Widget> _correction(String s, VoidCallback? ecoute) {
    final d = differences(s, carte.reponse);
    return [
      if (juste ?? false) ...[
        RubriqueCarte(carte.dictee ? 'Votre réponse' : 'Réponse'),
        Row(
          children: [
            Expanded(child: Text.rich(_bonne(d.attendue, souligner: false))),
            if (ecoute != null) HautParleur(ecouter: ecoute, texte: carte.texteComplet),
          ],
        ),
        ResultatEntrainement(texte: carte.texteComplet),
      ] else ...[
        EncadreReponse(
          titre: 'Votre réponse',
          icone: Icons.cancel,
          fond: CouleursStrata.etatAmbre,
          bord: CouleursStrata.ambre,
          encre: CouleursStrata.marine,
          contenu: Text.rich(_mots(d.saisie, const TextStyle(decoration: TextDecoration.lineThrough))),
        ),
        const SizedBox(height: 8),
        EncadreReponse(
          titre: 'Bonne réponse',
          icone: Icons.check_circle,
          fond: CouleursStrata.vertClair,
          bord: CouleursStrata.vertFonce,
          encre: CouleursStrata.vertTexte,
          contenu: Text.rich(_bonne(d.attendue, souligner: true)),
          droite: ecoute == null ? null : HautParleur(ecouter: ecoute, texte: carte.texteComplet),
          dessous: ResultatEntrainement(texte: carte.texteComplet),
        ),
        if (compterJuste case final compter?) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: compter,
              icon: const Icon(Icons.thumb_up_outlined),
              label: const Text('Compter juste'),
            ),
          ),
        ],
      ],
      if (carte.dictee && !carte.sansTraduction) ...[
        const SizedBox(height: 12),
        const RubriqueCarte('Traduction'),
        Text(carte.question, style: _police.copyWith(fontSize: 16)),
      ],
    ];
  }

  /// La bonne réponse : la phrase entière, le mot retiré en vert ; pour une dictée, les mots manqués.
  TextSpan _bonne(List<MotCompare> attendue, {required bool souligner}) {
    final marque = TextStyle(
      color: CouleursStrata.vertTexte,
      fontWeight: FontWeight.w700,
      decoration: souligner ? TextDecoration.underline : null,
    );
    if (carte.phrase == null) return _mots(attendue, marque);
    return phraseCompletee(carte, phrase: carte.phraseSansIndice!, souligner: souligner);
  }

  TextSpan _mots(List<MotCompare> mots, TextStyle marque) => TextSpan(
    style: _police,
    children: [
      for (final (i, m) in mots.indexed) ...[
        if (i > 0) const TextSpan(text: ' '),
        TextSpan(text: m.mot, style: m.differe ? marque : null),
      ],
    ],
  );
}

/// Le grand bouton rond d'une carte, son libellé dessous : « Réécouter » de la dictée, qui se lit seule une fois à
/// l'arrivée, « Lire » de la lecture à voix haute (US-65).
class GrandBoutonRond extends StatelessWidget {
  const GrandBoutonRond({super.key, required this.icone, required this.libelle, required this.action});
  final IconData icone;
  final String libelle;
  final VoidCallback? action;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: action != null,
    label: libelle,
    excludeSemantics: true,
    onTap: action,
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: action,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: action == null ? CouleursStrata.grisMoyen : CouleursStrata.marine,
              child: Icon(icone, size: 34, color: CouleursStrata.surMarine),
            ),
            const SizedBox(height: 4),
            Text(
              libelle,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: CouleursStrata.marine),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Une réponse dans son cadre : la bonne en vert, celle de l'apprenant en ambre.
class EncadreReponse extends StatelessWidget {
  const EncadreReponse({
    super.key,
    required this.titre,
    required this.icone,
    required this.fond,
    required this.bord,
    required this.encre,
    required this.contenu,
    this.droite,
    this.dessous,
  });
  final String titre;
  final IconData icone;
  final Color fond;
  final Color bord;
  final Color encre;
  final Widget contenu;
  final Widget? droite;

  /// Sous le contenu, dans le cadre : la lecture d'entraînement de la phrase (US-96 CA-2).
  final Widget? dessous;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
    decoration: BoxDecoration(
      color: fond,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: bord, width: 1.5),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icone, size: 18, color: encre),
                      const SizedBox(width: 6),
                      Text(
                        titre,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: encre),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  contenu,
                ],
              ),
            ),
            ?droite,
          ],
        ),
        ?dessous,
      ],
    ),
  );
}

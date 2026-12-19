// Composants d'une carte, partagés par la vérification (US-07) et la séance (US-12) : un même élément graphique a
// la même forme partout (décision du 29/11/2026). Étiquettes de type et de palier, rubriques, propositions d'un QCM,
// texte avec code, section d'origine dépliable.
import 'package:material_ui/material_ui.dart';

import '../donnees/depot_verification.dart' show SectionOrigine;
import '../regles/ecoute.dart' show estTraduction;
import '../theme/couleurs_strata.dart';

/// Les trois paliers d'une carte (RG-47) : icône, nom et définition.
const paliersCarte = {
  'simple': (Icons.signal_cellular_alt_1_bar, 'Simple', 'Une définition, un fait à retenir.'),
  'intermediaire': (
    Icons.signal_cellular_alt_2_bar,
    'Intermédiaire',
    'Relier deux notions, savoir quand les appliquer.',
  ),
  'expert': (Icons.signal_cellular_alt, 'Expert', 'Raisonner sur un cas, repérer un piège.'),
};

/// L'icône et le nom d'un type de carte, d'après son code (`type_carte`) ; chaque type de mot a le sien (retour d'usage
/// du 19/12) ; une traduction d'un sujet se reconnaît à sa [question] ; une autre carte est une question ouverte ou un
/// QCM. [deDocument] : une phrase à compléter tirée d'un document a le nom de son type dans « Types de cartes » (US-97).
(IconData, String) typeDeCarte(String code, {required bool qcm, String question = '', bool deDocument = false}) =>
    switch (code) {
      'reconnaissance' => (Icons.translate, 'Sens du mot'),
      'sens' => (Icons.checklist, 'Trouver le mot'),
      'definition' => (Icons.menu_book, 'Définition'),
      'formes' => (Icons.view_list, 'Formes'),
      _ when estTraduction(code, question) => (Icons.translate, 'Traduction'),
      'phrase_a_trous' => (Icons.edit, 'Phrase à trous'),
      'regle' => (Icons.rule, 'Règle'),
      'phrase_a_completer' when deDocument => (Icons.edit, 'Phrase à trous'),
      'phrase_a_completer' => (Icons.rule, 'Grammaire'),
      'phrase_a_reconstruire' => (Icons.reorder, 'Phrase à reconstruire'),
      'dictee' => (Icons.hearing, 'Dictée'),
      'lecture' => (Icons.mic_none, 'À voix haute'),
      _ => qcm ? (Icons.checklist, 'QCM') : (Icons.short_text, 'Question ouverte'),
    };

/// La question d'une carte, à la même taille en séance et à la vérification (US-27 CA-3) : 18, marine.
class QuestionCarte extends StatelessWidget {
  const QuestionCarte(this.question, {super.key});
  final String question;

  @override
  Widget build(BuildContext context) => Text(
    question,
    key: const ValueKey('question'),
    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 18, height: 1.33, color: CouleursStrata.marine),
  );
}

/// L'éclaircissement sans le libellé « En savoir plus : » qui l'ouvre souvent : la rubrique le porte déjà.
String eclaircissement(String texte) {
  final sans = texte.replaceFirst(RegExp(r'^\s*En savoir plus\s*:\s*', caseSensitive: false), '');
  return sans.isEmpty ? sans : sans[0].toUpperCase() + sans.substring(1);
}

class RubriqueCarte extends StatelessWidget {
  const RubriqueCarte(this.titre, {super.key});
  final String titre;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      titre.toUpperCase(),
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: CouleursStrata.texte),
    ),
  );
}

/// Étiquette d'information (type, palier) : coins presque carrés et fond pâle, comme les étiquettes d'état.
class EtiquetteCarte extends StatelessWidget {
  const EtiquetteCarte({super.key, required this.icone, required this.libelle, required this.fond, this.note});
  final IconData icone;
  final String libelle;
  final Color fond;
  final String? note;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(4)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icone, size: 17, color: CouleursStrata.marine),
        const SizedBox(width: 6),
        // Coupé par des points de suspension s'il manque de place (liste des cartes, US-09), jamais débordant.
        Flexible(
          child: Text(
            libelle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: CouleursStrata.marine),
          ),
        ),
        if (note != null) ...[
          Text(' · ', style: TextStyle(fontSize: 13, color: CouleursStrata.marine)),
          Text(note!, style: TextStyle(fontSize: 13, color: CouleursStrata.marine)),
        ],
      ],
    ),
  );
}

/// État d'une proposition de QCM : avant la réponse, la bonne réponse, ou la réponse fausse choisie.
enum EtatProposition { neutre, juste, fausse }

/// Une proposition d'un QCM (US-07 CA-12, US-12 CA-6 et CA-7) : un rond à cocher ; la bonne est sur fond vert pâle,
/// cochée et marquée d'une mention (« Bonne réponse ») ; une réponse fausse choisie est sur fond ambre pâle, marquée
/// « Votre réponse » en ambre plein. Jamais par la couleur seule, et sans rouge (règle de couleur du 27/11).
class PropositionQcm extends StatelessWidget {
  const PropositionQcm({
    super.key,
    required this.texte,
    this.etat = EtatProposition.neutre,
    this.mention,
    this.toucher,
  });

  final String texte;
  final EtatProposition etat;

  /// Mention sous le texte ; par défaut « Bonne réponse » ou « Votre réponse » selon l'état.
  final String? mention;

  /// Appui sur la proposition (séance, avant la réponse) ; null quand elle ne se touche pas.
  final VoidCallback? toucher;

  @override
  Widget build(BuildContext context) {
    final (Color? fond, Color bord, double epaisseur, IconData icone, Color couleurIcone) = switch (etat) {
      EtatProposition.neutre => (
        null,
        CouleursStrata.filet,
        1.0,
        Icons.radio_button_unchecked,
        CouleursStrata.grisMoyen,
      ),
      EtatProposition.juste => (
        CouleursStrata.vertClair,
        CouleursStrata.vertFonce,
        1.5,
        Icons.check_circle,
        CouleursStrata.vertFonce,
      ),
      EtatProposition.fausse => (
        CouleursStrata.etatAmbre,
        CouleursStrata.ambre,
        1.5,
        Icons.cancel,
        CouleursStrata.marine,
      ),
    };
    final texteMention =
        mention ??
        switch (etat) {
          EtatProposition.juste => 'Bonne réponse',
          EtatProposition.fausse => 'Votre réponse',
          EtatProposition.neutre => null,
        };
    final forme = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
      side: BorderSide(color: bord, width: epaisseur),
    );
    return Padding(
      key: etat == EtatProposition.juste ? const ValueKey('juste') : null,
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: fond ?? Colors.transparent,
        shape: forme,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: toucher,
          child: ConstrainedBox(
            // 42 dp, et 48 dp de zone d'appui avec l'espacement (maquette de la séance).
            constraints: const BoxConstraints(minHeight: 42),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icone, size: 20, color: couleurIcone),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(texte, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15)),
                        if (texteMention != null && etat == EtatProposition.fausse)
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: CouleursStrata.ambre,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              texteMention,
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: CouleursStrata.marine),
                            ),
                          )
                        else if (texteMention != null)
                          Text(
                            texteMention,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: CouleursStrata.vertTexte,
                            ),
                          ),
                      ],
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

/// Un texte qui peut contenir des extraits de code entre ``` : chaque extrait va dans un bloc à chasse fixe,
/// qui passe à la ligne au lieu de défiler de côté (remarque d'US-07).
class TexteAvecCode extends StatelessWidget {
  const TexteAvecCode(this.texte, {super.key});
  final String texte;

  @override
  Widget build(BuildContext context) {
    final morceaux = <Widget>[];
    var debut = 0;
    for (final m in RegExp(r'```[\w+-]*\n?([\s\S]*?)```').allMatches(texte)) {
      _ajouterTexte(context, morceaux, texte.substring(debut, m.start));
      morceaux.add(_BlocCode(m.group(1)!.trimRight()));
      debut = m.end;
    }
    _ajouterTexte(context, morceaux, texte.substring(debut));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: morceaux);
  }

  void _ajouterTexte(BuildContext context, List<Widget> morceaux, String bout) {
    final propre = bout.trim();
    if (propre.isEmpty) return;
    morceaux.add(Text(propre, style: Theme.of(context).textTheme.bodyLarge));
  }
}

class _BlocCode extends StatelessWidget {
  const _BlocCode(this.code);
  final String code;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: CouleursStrata.codeFond,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: CouleursStrata.codeFilet),
    ),
    child: Text(
      code,
      style: TextStyle(fontFamily: 'monospace', fontSize: 13, height: 1.45, color: CouleursStrata.codeTexte),
    ),
  );
}

// ------------------------------------------------------------------------------------- approfondissement

/// La mention qui précède un approfondissement (US-48 CA-3, CA-4).
String mentionApprofondissement({required bool sansCours}) =>
    'Rédigé par l’IA, non vérifié${sansCours ? ' · sans le texte du cours' : ''}';

/// La mention qui précède l'explication d'une erreur (US-68 CA-3).
const mentionExplication = 'Votre erreur, expliquée par l’IA, non vérifié';

/// « Approfondir » (US-48 CA-1) : ampoule, contour, à la fin de « En savoir plus » ; une roue pendant l'attente
/// (CA-2). Le lecteur d'écran le lit « Approfondir la carte avec l'IA » (CA-7). [erreur] : « Expliquer », après une
/// réponse fausse (US-68 CA-1, CA-7).
class BoutonApprofondir extends StatelessWidget {
  const BoutonApprofondir({super.key, required this.approfondir, this.enAttente = false, this.erreur = false});
  final VoidCallback approfondir;
  final bool enAttente;
  final bool erreur;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: OutlinedButton.icon(
      key: ValueKey(erreur ? 'expliquer' : 'approfondir'),
      onPressed: enAttente ? null : approfondir,
      icon: enAttente
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(key: ValueKey('approfondir-attente'), strokeWidth: 2),
            )
          : const Icon(Icons.lightbulb_outline),
      label: Semantics(
        label: erreur ? 'Expliquer mon erreur avec l’IA' : 'Approfondir la carte avec l’IA',
        excludeSemantics: true,
        child: Text(erreur ? 'Expliquer' : 'Approfondir'),
      ),
    ),
  );
}

/// L'approfondissement d'une carte, sous l'éclaircissement, précédé de sa mention (US-48 CA-3) ; le même en séance,
/// à la vérification et dans la liste des cartes (CA-6). Annoncé par le lecteur d'écran à son arrivée (CA-7).
class BlocApprofondissement extends StatelessWidget {
  const BlocApprofondissement({super.key, required this.texte, required this.sansCours}) : erreur = false;

  /// L'explication d'une erreur (US-68 CA-3) : le même bloc, sa mention à elle.
  const BlocApprofondissement.erreur({super.key, required this.texte}) : sansCours = false, erreur = true;

  final String texte;

  final bool erreur;

  /// La carte n'a pas de section d'origine (écrite à la main) : l'IA n'a eu que la carte (CA-4).
  final bool sansCours;

  @override
  Widget build(BuildContext context) {
    final mention = erreur ? mentionExplication : mentionApprofondissement(sansCours: sansCours);
    return Semantics(
      key: ValueKey(erreur ? 'explication' : 'approfondissement'),
      liveRegion: true,
      container: true,
      label: '$mention. $texte',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.only(left: 12),
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: CouleursStrata.filet, width: 3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.lightbulb_outline, size: 16, color: CouleursStrata.texteSecondaire),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    mention,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: CouleursStrata.texteSecondaire, fontStyle: FontStyle.italic),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            TexteAvecCode(texte),
          ],
        ),
      ),
    );
  }
}

// -------------------------------------------------------------------------------------------- section

/// La section d'origine, repliée sous la carte ; elle se déplie sur place (CA-12, EF-06).
/// La ligne de contexte d'une carte, entre ses étiquettes et sa question (US-12 CA-9, essai du 29/11/2026) : le
/// module, puis le titre de la section d'origine, ou le nom du fichier si la section n'a pas de titre ; le module
/// seul pour une carte écrite à la main (US-46 CA-5). Une seule ligne ; la même à la vérification et dans la séance.
class LigneContexte extends StatelessWidget {
  const LigneContexte({super.key, required this.module, required this.section, this.sujet});
  final String module;

  /// Le sujet de grammaire de la carte (US-56).
  final String? sujet;
  final SectionOrigine? section;

  @override
  Widget build(BuildContext context) {
    final texte = switch (section) {
      final s? => '$module · ${s.titre ?? s.fichier}',
      null => [module, ?sujet].join(' · '),
    };
    return Semantics(
      label: 'Contexte : $texte',
      excludeSemantics: true,
      child: Row(
        key: const ValueKey('contexte'),
        children: [
          Icon(Icons.bookmark_border, size: 16, color: CouleursStrata.texte),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              texte,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: CouleursStrata.texte),
            ),
          ),
        ],
      ),
    );
  }
}

class VueSection extends StatelessWidget {
  const VueSection({super.key, required this.section, required this.ouverte, required this.basculer});
  final SectionOrigine section;
  final bool ouverte;
  final VoidCallback basculer;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    return Material(
      color: CouleursStrata.fond,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: CouleursStrata.filet),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: basculer,
            child: Semantics(
              button: true,
              expanded: ouverte,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 64),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: CouleursStrata.grisClair,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(switch (section.typeRessource) {
                          'notebook' => Icons.data_object,
                          'markdown' => Icons.article_outlined,
                          'photos' => Icons.photo_library_outlined,
                          _ => Icons.picture_as_pdf_outlined,
                        }, color: CouleursStrata.marine),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Section d’origine', style: textes.bodySmall?.copyWith(color: CouleursStrata.texte)),
                            Text(
                              section.titre ?? section.fichier,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: textes.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              section.fichier,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textes.bodySmall?.copyWith(color: CouleursStrata.texte),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 48,
                        height: 48,
                        child: Icon(ouverte ? Icons.expand_less : Icons.expand_more, color: CouleursStrata.marine),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (ouverte)
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: CouleursStrata.filet)),
              ),
              child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 14), child: TexteAvecCode(section.contenu)),
            ),
        ],
      ),
    );
  }
}

// Voir le texte d'une ressource (demande de l'utilisateur du 17/12/2026, avec US-82) : un appui sur sa ligne, dans
// la fiche du module, ouvre son texte. Le Markdown d'une transcription s'affiche mis en forme : titres, listes,
// tableaux, gras ; les marques de la transcription ([illisible], […], [figure : …]) sont surlignées en ambre, pour
// repérer ce qu'il faut relire ou reprendre en photo.
import 'package:material_ui/material_ui.dart';

import '../theme/couleurs_strata.dart';
import 'composants_fiche.dart';
import 'titre_barre.dart';

class EcranRessource extends StatelessWidget {
  const EcranRessource({super.key, required this.titre, required this.detail, required this.contenu});

  final String titre;

  /// Le type et les sections (« Photos · 6 sections »), en sous-titre.
  final String detail;
  final String contenu;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: CouleursStrata.grisClair,
    appBar: AppBar(title: TitreBarre(titre, sousTitre: detail)),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        CadreFiche(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: SelectionArea(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: blocsMarkdown(context, contenu)),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Les marques laissées par la transcription (consigne d'US-82) et le gras.
final _marques = RegExp(r'(\[illisible\]|\[…\]|\[\.\.\.\]|\[figure\s*:[^\]]*\]|\*\*[^*]+\*\*)');

/// Une ligne de texte, avec le gras et les marques surlignées.
TextSpan ligneMarkdown(String texte, TextStyle style) {
  final morceaux = <InlineSpan>[];
  var debut = 0;
  for (final m in _marques.allMatches(texte)) {
    if (m.start > debut) morceaux.add(TextSpan(text: texte.substring(debut, m.start)));
    final t = m.group(0)!;
    morceaux.add(
      t.startsWith('**')
          ? TextSpan(
              text: t.substring(2, t.length - 2),
              style: const TextStyle(fontWeight: FontWeight.w700),
            )
          : TextSpan(
              text: t,
              style: TextStyle(backgroundColor: CouleursStrata.ambre, color: CouleursStrata.surAmbre),
            ),
    );
    debut = m.end;
  }
  if (debut < texte.length) morceaux.add(TextSpan(text: texte.substring(debut)));
  return TextSpan(style: style, children: morceaux);
}

/// Le texte découpé en blocs : titres, puces, tableaux et paragraphes.
List<Widget> blocsMarkdown(BuildContext context, String contenu) {
  final textes = Theme.of(context).textTheme;
  final corps = (textes.bodyLarge ?? const TextStyle()).copyWith(color: CouleursStrata.texte, height: 1.4);
  final blocs = <Widget>[];
  final lignes = contenu.split('\n');
  for (var i = 0; i < lignes.length; i++) {
    final ligne = lignes[i].trimRight();
    if (ligne.trim().isEmpty) continue;
    final titre = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(ligne);
    if (titre != null) {
      final niveau = titre.group(1)!.length;
      blocs.add(
        Padding(
          padding: EdgeInsets.only(top: blocs.isEmpty ? 0 : 16, bottom: 6),
          child: Semantics(
            header: true,
            child: Text.rich(
              ligneMarkdown(
                titre.group(2)!,
                ((niveau == 1 ? textes.titleLarge : textes.titleMedium) ?? const TextStyle()).copyWith(
                  color: CouleursStrata.marine,
                  fontWeight: niveau == 1 ? null : FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      );
      continue;
    }
    if (ligne.trimLeft().startsWith('|')) {
      final rangees = <List<String>>[];
      while (i < lignes.length && lignes[i].trimLeft().startsWith('|')) {
        final cellules = lignes[i].trim().replaceAll(RegExp(r'^\||\|$'), '').split('|').map((c) => c.trim()).toList();
        if (!cellules.every((c) => RegExp(r'^:?-{2,}:?$').hasMatch(c))) rangees.add(cellules);
        i++;
      }
      i--;
      final colonnes = rangees.fold(0, (n, r) => r.length > n ? r.length : n);
      blocs.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Table(
            border: TableBorder.all(color: CouleursStrata.filet),
            children: [
              for (final (k, r) in rangees.indexed)
                TableRow(
                  decoration: k == 0 ? BoxDecoration(color: CouleursStrata.etatBleu) : null,
                  children: [
                    for (var c = 0; c < colonnes; c++)
                      Padding(
                        padding: const EdgeInsets.all(6),
                        child: Text.rich(
                          ligneMarkdown(
                            c < r.length ? r[c] : '',
                            corps.copyWith(fontSize: 14, fontWeight: k == 0 ? FontWeight.w700 : null),
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      );
      continue;
    }
    final puce = RegExp(r'^\s*[-*•]\s+(.*)$').firstMatch(ligne);
    blocs.add(
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: puce == null
            ? Text.rich(ligneMarkdown(ligne, corps))
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('•  ', style: corps),
                  Expanded(child: Text.rich(ligneMarkdown(puce.group(1)!, corps))),
                ],
              ),
      ),
    );
  }
  return blocs;
}

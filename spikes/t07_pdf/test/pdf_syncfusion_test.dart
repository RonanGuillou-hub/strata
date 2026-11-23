// Spike T-07 (jetable) : extraction du texte d'un PDF et découpage en sections avec syncfusion_flutter_pdf.
// Lancer : flutter test test/pdf_syncfusion_test.dart  (les PDF sont dans ../../import, hors dépôt).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

class Ligne {
  Ligne(this.page, this.haut, this.gauche, this.taille, this.gras, this.texte);
  final int page;
  final double haut, gauche, taille;
  final bool gras;
  final String texte;
}

class Section {
  Section(this.niveau, this.titre);
  final int niveau;
  final String titre;
  final buffer = StringBuffer();
}

/// Lignes du PDF, triées par page puis de haut en bas et de gauche à droite.
/// Le gras et la taille se lisent mot par mot (un emoji change la police d'un mot, pas de la ligne),
/// et le texte est recollé d'après l'écart réel entre les mots (l'interlettrage crée de faux espaces).
List<Ligne> lireLignes(PdfDocument doc) {
  final lignes = <Ligne>[];
  for (final l in PdfTextExtractor(doc).extractTextLines()) {
    final mots = l.wordCollection.where((m) => m.text.trim().isNotEmpty).toList();
    if (mots.isEmpty) continue;
    final texte = StringBuffer(mots.first.text.trim());
    for (var i = 1; i < mots.length; i++) {
      final ecart = mots[i].bounds.left - mots[i - 1].bounds.right;
      if (ecart > 0.2 * mots[i].fontSize) texte.write(' ');
      texte.write(mots[i].text.trim());
    }
    bool motGras(TextWord m) => m.fontStyle.contains(PdfFontStyle.bold) || m.fontName.toLowerCase().contains('bold');
    final lettres = mots.where((m) => RegExp(r'[A-Za-zÀ-ÿ0-9]').hasMatch(m.text)).toList();
    final gras = lettres.isNotEmpty && lettres.where(motGras).length * 2 > lettres.length;
    final taille = mots.map((m) => m.fontSize).reduce((a, b) => a > b ? a : b);
    lignes.add(Ligne(l.pageIndex, l.bounds.top, l.bounds.left, taille, gras, texte.toString()));
  }
  lignes.sort((a, b) {
    if (a.page != b.page) return a.page.compareTo(b.page);
    if ((a.haut - b.haut).abs() > 2) return a.haut.compareTo(b.haut);
    return a.gauche.compareTo(b.gauche);
  });
  return lignes;
}

/// Taille du texte courant : parmi les tailles qui portent au moins 20 % des caractères, la plus grande
/// (le code des cours est écrit plus petit et peut être aussi abondant que le texte).
double tailleDuCorps(List<Ligne> lignes) {
  final compte = <double, int>{};
  var total = 0;
  for (final l in lignes) {
    compte[l.taille] = (compte[l.taille] ?? 0) + l.texte.length;
    total += l.texte.length;
  }
  return compte.entries.where((e) => e.value >= 0.2 * total).map((e) => e.key).reduce((a, b) => a > b ? a : b);
}

/// Un titre est une ligne en gras, plus grande que le corps. Le niveau suit la taille (1 = la plus grande).
List<Section> decouper(List<Ligne> lignes) {
  final corps = tailleDuCorps(lignes);
  bool estTitre(Ligne l) => l.gras && l.taille > corps + 1;
  final tailles = lignes.where(estTitre).map((l) => l.taille).toSet().toList()..sort((a, b) => b.compareTo(a));
  final sections = <Section>[Section(0, '(début)')];
  for (final l in lignes) {
    if (estTitre(l)) {
      // Un titre sur deux lignes : on recolle à la section qui vient d'être ouverte.
      final derniere = sections.last;
      if (derniere.buffer.isEmpty && derniere.niveau == tailles.indexOf(l.taille) + 1) {
        sections[sections.length - 1] = Section(derniere.niveau, '${derniere.titre} ${l.texte}');
      } else {
        sections.add(Section(tailles.indexOf(l.taille) + 1, l.texte));
      }
    } else {
      sections.last.buffer.writeln(l.texte);
    }
  }
  return sections.where((s) => s.niveau > 0 || s.buffer.isNotEmpty).toList();
}

void main() {
  final dossier = Directory('../../import');
  final rapport = StringBuffer();

  for (final nom in ['02-What_is_preprocessing.pdf', 'Preprocessing with sklearn.pdf', 'Linear regressions.pdf', 'scan.pdf']) {
    test('T-07 : $nom', () {
      final chrono = Stopwatch()..start();
      final doc = PdfDocument(inputBytes: File('${dossier.path}/$nom').readAsBytesSync());
      final lignes = lireLignes(doc);
      final caracteres = lignes.fold<int>(0, (n, l) => n + l.texte.length);
      File('../sortie/$nom.txt')..createSync(recursive: true)..writeAsStringSync(lignes.map((l) => l.texte).join('\n'));
      rapport.writeln('===== $nom : ${doc.pages.count} pages, ${lignes.length} lignes, $caracteres caractères, '
          '${chrono.elapsedMilliseconds} ms');
      if (caracteres < 50 * doc.pages.count) {
        rapport.writeln('  → pas de texte exploitable (PDF scanné ?)');
      } else {
        rapport.writeln('  corps : ${tailleDuCorps(lignes)} pt');
        for (final s in decouper(lignes)) {
          final debut = s.buffer.toString().replaceAll('\n', ' ');
          rapport.writeln('  ${'  ' * s.niveau}[H${s.niveau}] ${s.titre}  (${s.buffer.length} car.) '
              '« ${debut.substring(0, debut.length.clamp(0, 70))} »');
        }
      }
      doc.dispose();
    });
  }

  tearDownAll(() => File('../rapport_syncfusion.txt').writeAsStringSync(rapport.toString()));
}

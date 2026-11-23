// Spike T-07 (jetable) : lecture d'un notebook Jupyter cellule par cellule, découpage d'après les titres Markdown.
// Lancer : flutter test test/notebook_test.dart  (les notebooks sont dans ../../import, hors dépôt).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

class Section {
  Section(this.niveau, this.titre);
  final int niveau;
  final String titre;
  final buffer = StringBuffer();
  var cellules = 0;
}

final titreMarkdown = RegExp(r'^(#{1,6})\s+(.+?)\s*#*\s*$');

/// Un notebook est un JSON : une liste de cellules « markdown » ou « code », dont le texte est dans `source`.
/// Une ligne Markdown qui commence par # ouvre une section ; le code est gardé dans la section en cours.
List<Section> decouper(Map<String, dynamic> notebook) {
  final sections = <Section>[Section(0, '(début)')];
  for (final cellule in (notebook['cells'] as List).cast<Map<String, dynamic>>()) {
    final source = cellule['source'];
    final texte = source is List ? source.join() : source as String;
    sections.last.cellules++;
    if (cellule['cell_type'] == 'markdown') {
      for (final ligne in const LineSplitter().convert(texte)) {
        final titre = titreMarkdown.firstMatch(ligne);
        if (titre != null) {
          sections.add(Section(titre.group(1)!.length, titre.group(2)!));
        } else {
          sections.last.buffer.writeln(ligne);
        }
      }
    } else if (cellule['cell_type'] == 'code') {
      sections.last.buffer.writeln(texte); // les sorties (outputs) sont ignorées
    }
  }
  return sections.where((s) => s.niveau > 0 || s.buffer.toString().trim().isNotEmpty).toList();
}

void main() {
  final rapport = StringBuffer();
  for (final nom in ['02-What_is_preprocessing.ipynb', '03-Preprocessing_with_sklearn.ipynb']) {
    test('T-07 : $nom', () {
      final notebook = jsonDecode(File('../../import/$nom').readAsStringSync()) as Map<String, dynamic>;
      final cellules = notebook['cells'] as List;
      final types = cellules.map((c) => c['cell_type']).toList();
      rapport.writeln('===== $nom : ${cellules.length} cellules '
          '(${types.where((t) => t == 'markdown').length} markdown, ${types.where((t) => t == 'code').length} code)');
      for (final s in decouper(notebook)) {
        final debut = s.buffer.toString().trim().replaceAll('\n', ' ');
        rapport.writeln('  ${'  ' * s.niveau}[H${s.niveau}] ${s.titre}  (${s.buffer.length} car.) '
            '« ${debut.substring(0, debut.length.clamp(0, 60))} »');
      }
    });
  }
  tearDownAll(() => File('../rapport_notebook.txt').writeAsStringSync(rapport.toString()));
}

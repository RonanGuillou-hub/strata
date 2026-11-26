// US-03 : lire et découper une ressource au moment de l'ajout (PDF, notebook). Règles de découpage du spike T-07.
// Les PDF de test sont fabriqués ici même ; les vrais cours (dossier import/, hors dépôt) servent s'ils sont là.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:strata/donnees/lecture_ressources.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

/// Un PDF dont chaque ligne est (texte, taille, gras) ; une ligne vide passe à la page suivante.
Uint8List fabriquerPdf(List<(String, double, bool)> lignes) {
  final doc = PdfDocument();
  var page = doc.pages.add();
  var y = 0.0;
  for (final (texte, taille, gras) in lignes) {
    if (texte.isEmpty) {
      page = doc.pages.add();
      y = 0;
      continue;
    }
    final police = PdfStandardFont(PdfFontFamily.helvetica, taille, style: gras ? PdfFontStyle.bold : PdfFontStyle.regular);
    page.graphics.drawString(texte, police, bounds: Rect.fromLTWH(0, y, 500, taille * 1.6));
    y += taille * 1.8;
  }
  final octets = Uint8List.fromList(doc.saveSync());
  doc.dispose();
  return octets;
}

const corps = 'Les données réelles sont rarement prêtes à servir telles quelles pour entraîner un modèle.';

Uint8List notebook(List<Map<String, Object>> cellules) =>
    Uint8List.fromList(utf8.encode(jsonEncode({'cells': cellules, 'nbformat': 4})));

Map<String, Object> markdown(String texte) => {'cell_type': 'markdown', 'source': const LineSplitter().convert(texte).map((l) => '$l\n').toList()};
Map<String, Object> code(String texte, {String sortie = ''}) => {
      'cell_type': 'code',
      'source': [texte],
      'outputs': [
        {'output_type': 'stream', 'text': [sortie]},
      ],
    };

void main() {
  test('US-03 CA-2 : le type de ressource se reconnaît à l’extension, sans tenir compte des majuscules', () {
    expect(typeDuFichier('Preprocessing with sklearn.pdf'), 'pdf');
    expect(typeDuFichier('COURS.PDF'), 'pdf');
    expect(typeDuFichier('03-Preprocessing.ipynb'), 'notebook');
    expect(typeDuFichier('cours.docx'), isNull, reason: 'format non accepté (CA-6)');
    expect(typeDuFichier('notes'), isNull);
  });

  group('PDF', () {
    test('US-03 CA-3 : un PDF contenant du texte est découpé en sections d’après ses titres', () {
      final pdf = fabriquerPdf([
        ('Préparer les données', 20, true),
        (corps, 11, false),
        (corps, 11, false),
        ('Valeurs manquantes', 15, true),
        (corps, 11, false),
        ('On les remplace par la moyenne de la colonne.', 11, false),
        // Apostrophe droite : la police standard qui fabrique ce PDF de test n'écrit pas l'apostrophe typographique.
        ("Mise à l'échelle", 15, true),
        (corps, 11, false),
      ]);
      final lue = lireRessource(codeType: 'pdf', nomFichier: 'Preprocessing.pdf', octets: pdf);
      expect([for (final s in lue.sections) (s.niveau, s.titre)], [
        (1, 'Préparer les données'),
        (2, 'Valeurs manquantes'),
        (2, "Mise à l'échelle"),
      ]);
      expect([for (final s in lue.sections) s.rang], [1, 2, 3]);
      expect(lue.sections[1].contenu, contains('moyenne de la colonne'));
      expect(lue.contenu, contains('Valeurs manquantes'));
      expect(lue.nomFichier, 'Preprocessing.pdf');
    });

    test('US-03 CA-3 : un titre écrit sur deux lignes forme un seul titre', () {
      final pdf = fabriquerPdf([
        ('Préparer les données', 20, true),
        ('avec scikit-learn', 20, true),
        (corps, 11, false),
        (corps, 11, false),
      ]);
      final lue = lireRessource(codeType: 'pdf', nomFichier: 'cours.pdf', octets: pdf);
      expect(lue.sections.single.titre, 'Préparer les données avec scikit-learn');
    });

    test('US-03 CA-3 : le texte placé avant le premier titre forme une section qui porte le nom du fichier', () {
      final pdf = fabriquerPdf([(corps, 11, false), (corps, 11, false), ('Valeurs manquantes', 15, true), (corps, 11, false)]);
      final lue = lireRessource(codeType: 'pdf', nomFichier: 'cours.pdf', octets: pdf);
      expect([for (final s in lue.sections) s.titre], ['cours.pdf', 'Valeurs manquantes']);
    });

    test('US-03 CA-5 : un PDF sans titre repéré forme une seule section, qui porte le nom du fichier', () {
      final pdf = fabriquerPdf([(corps, 11, false), (corps, 11, false), (corps, 11, false)]);
      final lue = lireRessource(codeType: 'pdf', nomFichier: 'notes.pdf', octets: pdf);
      expect(lue.sections, hasLength(1));
      expect(lue.sections.single.titre, 'notes.pdf');
      expect(lue.sections.single.contenu, contains('rarement prêtes'));
    });

    test('US-03 CA-7 : un PDF sans texte exploitable est refusé, avec un conseil', () {
      final pdf = fabriquerPdf([('Page 1', 9, false), ('', 0, false), ('Page 2', 9, false)]);
      expect(
        () => lireRessource(codeType: 'pdf', nomFichier: 'scan.pdf', octets: pdf),
        throwsA(isA<SansTexteExploitable>().having((e) => e.message, 'message', allOf(contains('texte lisible'), contains('notebook')))),
      );
    });

    test('US-03 CA-6 : un fichier qui n’est pas un PDF est refusé, avec les formats acceptés', () {
      expect(
        () => lireRessource(codeType: 'pdf', nomFichier: 'cours.docx', octets: Uint8List.fromList([1, 2, 3])),
        throwsA(isA<FormatNonAccepte>().having((e) => e.message, 'message', allOf(contains('PDF'), contains('.ipynb')))),
      );
      expect(
        () => lireRessource(codeType: 'pdf', nomFichier: 'faux.pdf', octets: Uint8List.fromList(utf8.encode('pas un PDF'))),
        throwsA(isA<FormatNonAccepte>()),
      );
    });
  });

  group('Notebook', () {
    test('US-03 CA-4 : un notebook est découpé d’après les titres de ses cellules Markdown, sans les sorties', () {
      final nb = notebook([
        markdown('# Préparer les données\nPourquoi préparer ?'),
        code('import pandas as pd', sortie: 'SORTIE À IGNORER'),
        markdown('## Valeurs manquantes\nOn remplace par la moyenne.'),
        code('df.fillna(df.mean())'),
        markdown('## Mise à l’échelle'),
        code('StandardScaler().fit(X)'),
      ]);
      final lue = lireRessource(codeType: 'notebook', nomFichier: '03-Preprocessing.ipynb', octets: nb);
      expect([for (final s in lue.sections) (s.niveau, s.titre)], [
        (1, 'Préparer les données'),
        (2, 'Valeurs manquantes'),
        (2, 'Mise à l’échelle'),
      ]);
      expect(lue.sections[1].contenu, allOf(contains('moyenne'), contains('df.fillna')));
      expect(lue.contenu, isNot(contains('SORTIE À IGNORER')));
    });

    test('US-03 CA-5 : un notebook sans titre forme une seule section, qui porte le nom du fichier', () {
      final nb = notebook([markdown('Quelques notes sans titre.'), code('print(1)')]);
      final lue = lireRessource(codeType: 'notebook', nomFichier: 'brouillon.ipynb', octets: nb);
      expect(lue.sections.single.titre, 'brouillon.ipynb');
      expect(lue.sections.single.contenu, contains('print(1)'));
    });

    test('US-03 CA-6 : un fichier qui n’est pas un notebook est refusé, avec les formats acceptés', () {
      for (final (nom, octets) in [
        ('cours.txt', Uint8List.fromList(utf8.encode('texte'))),
        ('casse.ipynb', Uint8List.fromList(utf8.encode('{pas du json'))),
        ('autre.ipynb', Uint8List.fromList(utf8.encode('{"pas": "de cellules"}'))),
      ]) {
        expect(
          () => lireRessource(codeType: 'notebook', nomFichier: nom, octets: octets),
          throwsA(isA<FormatNonAccepte>().having((e) => e.message, 'message', contains('PDF et notebook (.ipynb)'))),
          reason: nom,
        );
      }
    });
  });

  // Vrais cours du spike T-07, s'ils sont dans le dossier import/ (hors dépôt, absent de l'intégration continue).
  group('Cours réels (dossier import/)', () {
    final dossier = Directory('import');
    final present = dossier.existsSync();
    Uint8List fichier(String nom) => File('${dossier.path}/$nom').readAsBytesSync();

    test('US-03 CA-3 : le PDF d’un cours écrit donne ses sections', () {
      final lue = lireRessource(codeType: 'pdf', nomFichier: 'Preprocessing with sklearn.pdf', octets: fichier('Preprocessing with sklearn.pdf'));
      expect(lue.sections.length, greaterThanOrEqualTo(5));
    }, skip: !present);

    test('US-03 CA-4 : le notebook du même cours donne ses sections', () {
      final lue = lireRessource(codeType: 'notebook', nomFichier: '03-Preprocessing_with_sklearn.ipynb', octets: fichier('03-Preprocessing_with_sklearn.ipynb'));
      expect(lue.sections.length, greaterThanOrEqualTo(5));
    }, skip: !present);

    test('US-03 CA-7 : le PDF scanné est refusé', () {
      expect(() => lireRessource(codeType: 'pdf', nomFichier: 'scan.pdf', octets: fichier('scan.pdf')), throwsA(isA<SansTexteExploitable>()));
    }, skip: !present);
  });
}

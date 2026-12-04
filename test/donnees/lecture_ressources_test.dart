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
    final police = PdfStandardFont(
      PdfFontFamily.helvetica,
      taille,
      style: gras ? PdfFontStyle.bold : PdfFontStyle.regular,
    );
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

Map<String, Object> markdown(String texte) => {
  'cell_type': 'markdown',
  'source': const LineSplitter().convert(texte).map((l) => '$l\n').toList(),
};
Map<String, Object> code(String texte, {String sortie = ''}) => {
  'cell_type': 'code',
  'source': [texte],
  'outputs': [
    {
      'output_type': 'stream',
      'text': [sortie],
    },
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
      expect(
        [for (final s in lue.sections) (s.niveau, s.titre)],
        [(1, 'Préparer les données'), (2, 'Valeurs manquantes'), (2, "Mise à l'échelle")],
      );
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
      final pdf = fabriquerPdf([
        (corps, 11, false),
        (corps, 11, false),
        ('Valeurs manquantes', 15, true),
        (corps, 11, false),
      ]);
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

    test('US-03 CA-3 : l’indice d’une formule, un peu plus bas que sa ligne, reste dans sa ligne', () {
      // « weight Dt(i) for each » : le « t » est écrit à part, plus petit et 5 points plus bas, comme dans un PDF
      // exporté avec des formules.
      final doc = PdfDocument();
      final page = doc.pages.add();
      final corps11 = PdfStandardFont(PdfFontFamily.helvetica, 11);
      final indice = PdfStandardFont(PdfFontFamily.helvetica, 8);
      var x = 0.0;
      void ecrire(String texte, PdfFont police, double y) {
        page.graphics.drawString(texte, police, bounds: Rect.fromLTWH(x, y, 400, 20));
        x += police.measureString(texte).width;
      }

      ecrire('Each round keeps a weight D', corps11, 0);
      ecrire('t', indice, 5);
      ecrire('(i) for each observation.', corps11, 0);
      for (var i = 1; i <= 3; i++) {
        page.graphics.drawString(corps, corps11, bounds: Rect.fromLTWH(0, 20.0 * i, 500, 20));
      }
      final pdf = Uint8List.fromList(doc.saveSync());
      doc.dispose();
      final contenu = lireRessource(codeType: 'pdf', nomFichier: 'boosting.pdf', octets: pdf).sections.single.contenu;
      expect(const LineSplitter().convert(contenu).first, 'Each round keeps a weight Dt(i) for each observation.');
    });

    test('US-03 CA-3 : une lettre mathématique abîmée par l’extraction est rétablie, un reste illisible retiré', () {
      expect(texteLisible('multiplied by \uD835\u0C52 +α'), 'multiplied by 𝑒 +α');
      expect(texteLisible('constant \uD835\u0C4D so'), 'constant 𝑍 so');
      expect(texteLisible('intact 𝑒 📚'), 'intact 𝑒 📚');
      expect(texteLisible('orphelin \uD835a \uDC52 \uFFFD fin'), 'orphelin a   fin');
    });

    test('US-03 CA-3 : une fraction écrite sur deux niveaux se lit « 1/4 »', () {
      final doc = PdfDocument();
      final page = doc.pages.add();
      final police = PdfStandardFont(PdfFontFamily.helvetica, 11);
      final petite = PdfStandardFont(PdfFontFamily.helvetica, 8);
      const debut = 'Four observations start with weights =';
      page.graphics.drawString(debut, police, bounds: const Rect.fromLTWH(0, 10, 400, 20));
      final x = police.measureString(debut).width + 4;
      page.graphics.drawString('1', petite, bounds: Rect.fromLTWH(x, 5, 20, 12));
      page.graphics.drawString('4', petite, bounds: Rect.fromLTWH(x, 15, 20, 12));
      for (var i = 2; i <= 4; i++) {
        page.graphics.drawString(corps, police, bounds: Rect.fromLTWH(0, 20.0 * i, 500, 20));
      }
      final pdf = Uint8List.fromList(doc.saveSync());
      doc.dispose();
      final contenu = lireRessource(codeType: 'pdf', nomFichier: 'b.pdf', octets: pdf).sections.single.contenu;
      expect(const LineSplitter().convert(contenu).first, 'Four observations start with weights = 1/4');
    });

    test('US-03 CA-7 : un PDF sans texte exploitable est refusé, avec un conseil', () {
      final pdf = fabriquerPdf([('Page 1', 9, false), ('', 0, false), ('Page 2', 9, false)]);
      expect(
        () => lireRessource(codeType: 'pdf', nomFichier: 'scan.pdf', octets: pdf),
        throwsA(
          isA<SansTexteExploitable>().having(
            (e) => e.message,
            'message',
            allOf(contains('texte lisible'), contains('notebook')),
          ),
        ),
      );
    });

    test('US-03 CA-6 : un fichier qui n’est pas un PDF est refusé, avec les formats acceptés', () {
      expect(
        () => lireRessource(codeType: 'pdf', nomFichier: 'cours.docx', octets: Uint8List.fromList([1, 2, 3])),
        throwsA(
          isA<FormatNonAccepte>().having((e) => e.message, 'message', allOf(contains('PDF'), contains('.ipynb'))),
        ),
      );
      expect(
        () => lireRessource(
          codeType: 'pdf',
          nomFichier: 'faux.pdf',
          octets: Uint8List.fromList(utf8.encode('pas un PDF')),
        ),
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
      expect(
        [for (final s in lue.sections) (s.niveau, s.titre)],
        [(1, 'Préparer les données'), (2, 'Valeurs manquantes'), (2, 'Mise à l’échelle')],
      );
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
          throwsA(
            isA<FormatNonAccepte>().having(
              (e) => e.message,
              'message',
              contains('PDF, notebook (.ipynb) ou Markdown (.md)'),
            ),
          ),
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
      final lue = lireRessource(
        codeType: 'pdf',
        nomFichier: 'Preprocessing with sklearn.pdf',
        octets: fichier('Preprocessing with sklearn.pdf'),
      );
      expect(lue.sections.length, greaterThanOrEqualTo(5));
    }, skip: !present);

    test('US-03 CA-4 : le notebook du même cours donne ses sections', () {
      final lue = lireRessource(
        codeType: 'notebook',
        nomFichier: '03-Preprocessing_with_sklearn.ipynb',
        octets: fichier('03-Preprocessing_with_sklearn.ipynb'),
      );
      expect(lue.sections.length, greaterThanOrEqualTo(5));
    }, skip: !present);

    test('US-03 CA-3 : les formules d’un PDF gardent leurs indices dans la ligne, sans caractère illisible', () {
      final lue = lireRessource(
        codeType: 'pdf',
        nomFichier: 'xgboost-boosting.pdf',
        octets: fichier('xgboost-boosting.pdf'),
      );
      final section = lue.sections.firstWhere((s) => s.titre.startsWith('Algorithm'));
      // Les espaces autour des symboles suivent les mesures de la police mathématique : on n'exige que la même ligne.
      expect(section.contenu, matches(RegExp(r'weight 𝐷 ?𝑡 ?\(𝑖 ?\) for each observation')));
      expect(lue.contenu, isNot(contains('\uFFFD')));
      expect(lue.contenu, contains('multiplied by 𝑒'));
      expect(lue.contenu, contains('= 1/4'));
      expect(RegExp(r'[\u0C00-\u0FFF]').hasMatch(lue.contenu), isFalse, reason: 'plus de lettre abîmée');
      expect(const LineSplitter().convert(lue.contenu).where((l) => l.trim() == '𝑡'), isEmpty);
    }, skip: !present || !File('import/xgboost-boosting.pdf').existsSync());

    test('US-03 CA-7 : le PDF scanné est refusé', () {
      expect(
        () => lireRessource(codeType: 'pdf', nomFichier: 'scan.pdf', octets: fichier('scan.pdf')),
        throwsA(isA<SansTexteExploitable>()),
      );
    }, skip: !present);
  });
  group('Markdown', () {
    Uint8List md(String texte) => Uint8List.fromList(utf8.encode(texte));

    test('US-37 CA-1 : un fichier .md ou .markdown est une ressource Markdown, sans tenir compte des majuscules', () {
      expect(typeDuFichier('Notes de cours.md'), 'markdown');
      expect(typeDuFichier('NOTES.MD'), 'markdown');
      expect(typeDuFichier('notes.markdown'), 'markdown');
      expect(typeDuFichier('notes.mdx'), isNull);
    });

    test('US-37 CA-2 : les sections suivent les titres ; le texte avant le premier titre porte le nom du fichier', () {
      final lue = lireRessource(
        codeType: 'markdown',
        nomFichier: 'regression.md',
        octets: md(
          'Introduction sans titre.\n'
          '# Régression linéaire\nOn ajuste une droite.\n'
          '## Les moindres carrés\nOn minimise la somme des carrés.\n'
          '```python\n# un commentaire, pas un titre\nmodel.fit(X, y)\n```\n'
          '###### Niveau 6\nFin.\n',
        ),
      );
      expect(
        [for (final s in lue.sections) (s.niveau, s.titre)],
        [(0, 'regression.md'), (1, 'Régression linéaire'), (2, 'Les moindres carrés'), (6, 'Niveau 6')],
      );
      expect(lue.sections[0].contenu, 'Introduction sans titre.');
      expect(lue.sections[2].contenu, allOf(contains('# un commentaire, pas un titre'), contains('model.fit(X, y)')));
      expect(lue.codeType, 'markdown');
    });

    test('US-37 CA-2 : un bloc de code entre « ~~~ » protège aussi ses « # »', () {
      final lue = lireRessource(
        codeType: 'markdown',
        nomFichier: 'shell.md',
        octets: md('# Commandes\n~~~bash\n# installer\npip install sklearn\n~~~\nFin.'),
      );
      expect(lue.sections.single.titre, 'Commandes');
      expect(lue.sections.single.contenu, contains('# installer'));
    });

    test('US-37 CA-3 : sans titre, une seule section au nom du fichier ; vide, il est refusé', () {
      final lue = lireRessource(
        codeType: 'markdown',
        nomFichier: 'brouillon.md',
        octets: md('Quelques notes.\nSuite.'),
      );
      expect(lue.sections.single.titre, 'brouillon.md');
      expect(lue.sections.single.contenu, 'Quelques notes.\nSuite.');
      expect(
        () => lireRessource(codeType: 'markdown', nomFichier: 'vide.md', octets: md('  \n\n')),
        throwsA(isA<RessourceRefusee>().having((e) => e.message, 'message', contains('vide'))),
      );
    });

    test('US-37 CA-4 : le refus d’un format cite les trois formats acceptés', () {
      expect(
        () => lireRessource(codeType: 'markdown', nomFichier: 'notes.txt', octets: md('texte')),
        throwsA(
          isA<FormatNonAccepte>().having(
            (e) => e.message,
            'message',
            'Refusé : format non accepté. Formats acceptés : PDF, notebook (.ipynb) ou Markdown (.md).',
          ),
        ),
      );
    });
  });
}

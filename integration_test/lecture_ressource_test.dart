// Test de bout en bout : mesure, sur le téléphone, le temps de lecture d'un PDF d'une dizaine de pages (US-03 CA-12).
// Commande : scripts/tests-telephone.sh integration_test/lecture_ressource_test.dart
// Le PDF est fabriqué ici (texte dense, titres sur deux niveaux) : aucun cours n'entre dans le dépôt. Les tests de
// bout en bout tournent en mode debug, plus lent que l'application installée : la mesure est prudente.
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:strata/ecrans/selecteur_fichier.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

/// Dix pages d'un cours : un titre de partie par page, deux sous-titres, et des paragraphes de texte courant.
Uint8List coursDeDixPages() {
  final doc = PdfDocument();
  final titre = PdfStandardFont(PdfFontFamily.helvetica, 20, style: PdfFontStyle.bold);
  final sousTitre = PdfStandardFont(PdfFontFamily.helvetica, 15, style: PdfFontStyle.bold);
  final corps = PdfStandardFont(PdfFontFamily.helvetica, 11);
  const phrase = 'Les donnees reelles sont rarement pretes a servir telles quelles pour entrainer un modele ; '
      'il faut les nettoyer, traiter les valeurs manquantes et mettre les variables a la meme echelle. ';
  for (var p = 1; p <= 10; p++) {
    final g = doc.pages.add().graphics;
    var y = 0.0;
    g.drawString('Partie $p : preparer les donnees', titre, bounds: Rect.fromLTWH(0, y, 500, 30));
    y += 40;
    for (var s = 1; s <= 2; s++) {
      g.drawString('Etape $p.$s', sousTitre, bounds: Rect.fromLTWH(0, y, 500, 24));
      y += 30;
      for (var l = 0; l < 12; l++) {
        g.drawString(phrase.substring(0, 95), corps, bounds: Rect.fromLTWH(0, y, 520, 16));
        y += 16;
      }
      y += 10;
    }
  }
  final octets = Uint8List.fromList(doc.saveSync());
  doc.dispose();
  return octets;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('US-03 CA-12 : sur le téléphone, un PDF de dix pages se lit en moins de 5 secondes', (tester) async {
    final pdf = coursDeDixPages();
    final chrono = Stopwatch()..start();
    final lue = await tester.runAsync(() => lireEnArrierePlan('pdf', 'cours-10-pages.pdf', pdf));
    chrono.stop();
    // ignore: avoid_print
    print('US-03 CA-12 : PDF de 10 pages (${pdf.length ~/ 1024} Ko) lu en ${chrono.elapsedMilliseconds} ms, '
        '${lue!.sections.length} sections');
    expect(lue.sections.length, 30, reason: '10 parties et 20 étapes');
    expect(chrono.elapsedMilliseconds, lessThan(5000));
  });
}

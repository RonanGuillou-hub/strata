// Captures des écrans en clair et en sombre (US-91), pour valider la palette sur des images avant de l'essayer sur le
// téléphone. Écran d'un Galaxy A55 (411 × 891 points, 2,625 pixels par point), vraies polices de Strata.
//
// Usage (base du jeu d'essai, fabriquée par tool/jeu_essai.dart) :
//   STRATA_CAPTURES_BASE=/chemin/jeu.db STRATA_CAPTURES_SORTIE=/chemin/dossier flutter test tool/captures_theme.dart
// STRATA_CAPTURES_TEXTE=1.3 grossit le texte (US-91 CA-6 : la plus grande taille de police d'Android).
// Le fichier n'est pas un test (son nom ne finit pas par _test.dart) : seule cette commande le lance.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/ecrans/carte_cours.dart';
import 'package:strata/ecrans/verification.dart';
import 'package:strata/theme/theme_strata.dart';

import '../test/aides/cle.dart';
import '../test/aides/ecrans.dart';

Future<void> chargerPolice(String famille, List<String> fichiers) async {
  final chargeur = FontLoader(famille);
  for (final f in fichiers) {
    final octets = File(f).readAsBytesSync();
    chargeur.addFont(Future.value(ByteData.view(octets.buffer)));
  }
  await chargeur.load();
}

void main() {
  sqfliteFfiInit();
  final source = Platform.environment['STRATA_CAPTURES_BASE']!;
  final sortie = Directory(Platform.environment['STRATA_CAPTURES_SORTIE']!)..createSync(recursive: true);
  final texte = double.parse(Platform.environment['STRATA_CAPTURES_TEXTE'] ?? '1');

  setUpAll(() async {
    await chargerPolice('Atkinson Hyperlegible', [
      'assets/polices/AtkinsonHyperlegible-Regular.ttf',
      'assets/polices/AtkinsonHyperlegible-Bold.ttf',
    ]);
    // Le code et la clé, en chasse fixe : la police du PC, faute de celle d'Android.
    await chargerPolice('monospace', ['/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf']);
    await chargerPolice('Didact Gothic', ['assets/polices/DidactGothic-Regular.ttf']);
    final flutter = Platform.environment['FLUTTER_ROOT']!;
    await chargerPolice('MaterialIcons', ['$flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
  });

  for (final choix in [ChoixTheme.clair, ChoixTheme.sombre]) {
    testWidgets('captures ${choix.name}', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.625;
      tester.platformDispatcher.textScaleFactorTestValue = texte;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      choixTheme.value = choix;

      final copie = '${sortie.path}/copie-${choix.name}.db';
      File(source).copySync(copie);
      final base = await tester.runAsync(() => ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: copie));
      final cle = GlobalKey();

      Future<void> capturer(String nom) async {
        await attendreBase(tester);
        await tester.pump(const Duration(seconds: 1));
        final objet = cle.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await objet.toImage(pixelRatio: 1.5);
          final octets = await image.toByteData(format: ui.ImageByteFormat.png);
          final suffixe = texte == 1 ? '' : '-texte';
          File('${sortie.path}/$nom-${choix.name}$suffixe.png').writeAsBytesSync(octets!.buffer.asUint8List());
        });
      }

      await tester.pumpWidget(
        RepaintBoundary(
          key: cle,
          child: StrataApp(base: base!, coffre: CoffreMemoire()),
        ),
      );
      await attendreBase(tester);
      await capturer('1-accueil');

      // Séance : « Réviser » sur la carte du jour.
      final reviser = find.byWidgetPredicate(
        (w) => w.key is ValueKey<String> && '${(w.key! as ValueKey).value}'.startsWith('reviser-'),
      );
      await tester.tap(reviser.first);
      await attendreBase(tester);
      await capturer('2-seance');
      final navigateur = tester.state<NavigatorState>(find.byType(Navigator).first);
      navigateur.popUntil((r) => r.isFirst);
      await attendreBase(tester);

      // Vérification : le premier module généré.
      final lignes = await tester.runAsync(
        () => base.rawQuery(
          "SELECT module_id, nom FROM module WHERE etat_preparation = 'genere' ORDER BY module_id LIMIT 1",
        ),
      );
      final module = lignes!.single;
      navigateur.push(
        MaterialPageRoute<void>(
          builder: (_) => EcranVerification(
            moduleId: module['module_id']! as int,
            nomModule: module['nom']! as String,
            depot: DepotVerification(base),
          ),
        ),
      );
      await attendreBase(tester);
      await capturer('3-verification');
      navigateur.popUntil((r) => r.isFirst);
      await attendreBase(tester);

      // Modules d'un cours : les couleurs des états (onglet Cours, premier cours).
      await ongletCours(tester);
      await capturer('5-cours');
      final ml = find.widgetWithText(CarteCours, 'Machine learning');
      await tester.scrollUntilVisible(ml, 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(ml);
      await attendreBase(tester);
      await capturer('6-modules');
      // Fiche d'un module en préparation : l'encart des ressources et « Ajouter » (base de la maquette d'US-82).
      await tester.tap(find.text('Clustering'));
      await attendreBase(tester);
      await capturer('7-fiche-module');
      navigateur.popUntil((r) => r.isFirst);
      await attendreBase(tester);
      await tester.tap(find.byKey(const ValueKey('onglet-revisions')));
      await attendreBase(tester);

      // Paramètres.
      await tester.tap(find.byTooltip('Paramètres'));
      await attendreBase(tester);
      await capturer('4-parametres');

      await tester.runAsync(base.close);
    });
  }
}

// US-82 : ajouter un cours en photos depuis la fiche du module (maquette du 17/12/2026 : volet derrière « Ajouter »,
// grille de photos). L'appareil photo, la galerie, l'empreinte des photos et le service d'IA sont des doublures.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/ecrans/fiche_module.dart';
import 'package:strata/ecrans/ressource.dart';
import 'package:strata/theme/couleurs_strata.dart';
import 'package:strata/regles/generateur.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';
import '../aides/service_ia.dart';

/// Une image PNG d'un point : une photo que l'écran sait afficher.
Uint8List photo() =>
    base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

void main() {
  sqfliteFfiInit();
  late Database base;
  late Module module;
  late ServiceIaFactice service;
  late DepotCle depotCle;
  late List<Uint8List> galerie;
  late Map<Uint8List, List<bool>> empreintes;
  late int fichiers;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    final cours = await DepotCours(base).creer(nom: 'Méthode');
    module = await DepotModules(base).creer(coursId: cours.id, nom: 'Lean Canvas');
    service = ServiceIaFactice();
    depotCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
    await depotCle.enregistrer('sk-ant-cle-essai-1234');
    galerie = [photo(), photo()];
    empreintes = {};
    fichiers = 0;
  });
  tearDown(() => base.close());

  Future<void> ouvrirFiche(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranFicheModule(
          module: module,
          depotModules: DepotModules(base),
          depotRessources: DepotRessources(base),
          generateur: Generateur(base: base, service: service, depotCle: depotCle),
          choisir: () async {
            fichiers++;
            return null;
          },
          prendrePhotos: ({required appareil}) async => appareil ? [photo()] : galerie,
          empreinteDe: (jpeg) async => empreintes[jpeg],
        ),
      ),
    );
    await attendreBase(tester);
  }

  /// « Ajouter », « Des photos », puis « Galerie » : les photos de [galerie] dans la grille.
  Future<void> choisirPhotos(WidgetTester tester) async {
    await tester.tap(bouton('Ajouter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Des photos'));
    await attendreBase(tester);
    await tester.tap(bouton('Galerie'));
    await attendreBase(tester);
  }

  testWidgets('US-82 CA-1 : « Ajouter » propose un fichier ou des photos ; « Un fichier » ouvre le sélecteur', (
    tester,
  ) async {
    await ouvrirFiche(tester);
    await tester.tap(bouton('Ajouter'));
    await tester.pumpAndSettle();
    expect(find.text('Ajouter un document'), findsOneWidget);
    expect(find.text('Le cours à réviser : Strata en tire les cartes.'), findsOneWidget, reason: 'US-98 CA-2');
    expect(find.text('Un fichier'), findsOneWidget);
    await tester.tap(find.text('Un fichier'));
    await attendreBase(tester);
    expect(fichiers, 1);

    await tester.tap(bouton('Ajouter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Des photos'));
    await attendreBase(tester);
    expect(find.text('Photos à transcrire'), findsOneWidget);
    expect(find.text('Cadrez toute la page, bien à plat.'), findsOneWidget);
    expect(bouton('Appareil photo'), findsOneWidget);
    await tester.tap(bouton('Appareil photo'));
    await attendreBase(tester);
    expect(find.bySemanticsLabel('Page 1 sur 1'), findsOneWidget);
  });

  testWidgets('US-82 CA-2 : les photos en grille, numérotées ; une photo en double est signalée', (tester) async {
    final a = photo(), b = photo(), aBis = photo();
    galerie = [a, b, aBis];
    final e = List.generate(240, (i) => i.isEven);
    empreintes = {a: e, aBis: e, b: List.generate(240, (i) => i % 3 == 0)};
    await ouvrirFiche(tester);
    await choisirPhotos(tester);
    expect(find.text('Lean Canvas · 3 pages'), findsOneWidget);
    for (final n in [1, 2]) {
      expect(find.bySemanticsLabel('Page $n sur 3'), findsOneWidget);
    }
    expect(find.bySemanticsLabel('Page 3 sur 3, en double'), findsOneWidget);
    expect(find.text('En double'), findsOneWidget);
    expect(find.text('Les pages 1 et 3 sont la même photo. Retirez-en une.'), findsOneWidget);
    expect(find.byKey(const ValueKey('ajouter-photos')), findsOneWidget);
  });

  testWidgets('US-82 CA-2 : un appui ouvre « Avancer / Reculer / Retirer » ; l’ordre est celui des envois', (
    tester,
  ) async {
    final a = photo(), b = photo(), c = photo();
    galerie = [a, b, c];
    await ouvrirFiche(tester);
    await choisirPhotos(tester);
    await tester.tap(find.bySemanticsLabel('Page 1 sur 3'));
    await tester.pumpAndSettle();
    expect(find.text('Avancer'), findsOneWidget);
    await tester.tap(find.text('Reculer'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Page 3 sur 3'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retirer'));
    await tester.pumpAndSettle();
    expect(find.text('Lean Canvas · 2 pages'), findsOneWidget);

    await tester.tap(bouton('Transcrire 2 pages'));
    await attendreQue(tester, () => service.enAttente, quoi: 'l’appel de la page 1');
    expect(service.images.single, same(b));
    service.repondre('# Le Lean Canvas\nUne page.', modele: 'claude-sonnet-5-5');
    await attendreQue(tester, () => service.images.length == 2, quoi: 'l’appel de la page 2');
    expect(service.images.last, same(a));
  });

  testWidgets('US-82 CA-5 : « Transcrire » suit les pages (CA-4), puis la ressource « Photos » est sur la fiche', (
    tester,
  ) async {
    await ouvrirFiche(tester);
    await choisirPhotos(tester);
    await tester.tap(bouton('Transcrire 2 pages'));
    await attendreQue(tester, () => service.enAttente, quoi: 'l’appel de la page 1');
    await tester.pump(); // l'appel part avant la première image : la clé se lit sans attendre
    expect(find.text('Transcription'), findsOneWidget);
    expect(find.text('Page 1 sur 2'), findsOneWidget);
    expect(bouton('Arrêter'), findsOneWidget);
    expect(find.byKey(const ValueKey('page-en-cours')), findsOneWidget, reason: 'la page en cours tourne');
    service.repondre(
      '# Le Lean Canvas\nIl tient sur une page.',
      modele: 'claude-sonnet-5-5',
      jetonsEntree: 1800,
      jetonsSortie: 1050,
    );
    await attendreQue(tester, () => service.images.length == 2, quoi: 'l’appel de la page 2');
    await tester.pump();
    expect(find.text('Page 2 sur 2'), findsOneWidget);
    service.repondre('## Bloc 1\nLe problème.', modele: 'claude-sonnet-5-5', jetonsEntree: 1800, jetonsSortie: 1050);
    await attendreQue(tester, () => find.text('Le Lean Canvas').evaluate().isNotEmpty, quoi: 'la ressource');
    await tester.pumpAndSettle();
    expect(find.text('Photos · 2 sections'), findsOneWidget);
    expect(find.text('2 pages transcrites, 2 sections.'), findsOneWidget);
    expect(find.textContaining('\$'), findsNothing, reason: 'pas de prix sur l’écran (choix du 17/12)');

    // Un appui sur la ressource ouvre son texte, mis en forme.
    await tester.tap(find.text('Le Lean Canvas'));
    await attendreBase(tester);
    expect(find.text('Il tient sur une page.'), findsOneWidget);
    expect(find.text('Bloc 1'), findsOneWidget);
    expect(service.efforts, ['low', 'low']);
  });

  testWidgets('US-82 CA-4 : « Arrêter » garde les pages déjà transcrites', (tester) async {
    galerie = [photo(), photo(), photo()];
    await ouvrirFiche(tester);
    await choisirPhotos(tester);
    await tester.tap(bouton('Transcrire 3 pages'));
    await attendreQue(tester, () => service.enAttente, quoi: 'l’appel de la page 1');
    service.repondre('# Le Lean Canvas\nUne page.', modele: 'claude-sonnet-5-5');
    await attendreQue(tester, () => service.images.length == 2, quoi: 'l’appel de la page 2');
    await tester.tap(bouton('Arrêter'));
    await attendreQue(tester, () => find.text('Le Lean Canvas').evaluate().isNotEmpty, quoi: 'la ressource');
    await tester.pumpAndSettle();
    expect(find.text('Photos · 1 section'), findsOneWidget);
    expect(service.images, hasLength(2));
  });

  testWidgets('US-82 CA-6 : sans clé d’accès, l’écran le dit et « Transcrire » est grisé', (tester) async {
    depotCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
    await ouvrirFiche(tester);
    await choisirPhotos(tester);
    expect(find.text('Il manque la clé d’accès pour transcrire les photos.'), findsOneWidget);
    expect(tester.widget<ButtonStyleButton>(bouton('Transcrire 2 pages')).onPressed, isNull);
  });

  testWidgets('US-82 CA-3 : une clé Mistral transcrit aussi, l’écran ne réclame pas d’autre clé', (tester) async {
    depotCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
    await depotCle.enregistrer('mstrl_cle-essai-1234');
    await ouvrirFiche(tester);
    await choisirPhotos(tester);
    expect(find.textContaining('Il manque la clé'), findsNothing);
    expect(
      find.text('Medium peut oublier des mots, surtout sur une page en colonnes. Large est plus fidèle.'),
      findsOneWidget,
    );
    expect(tester.widget<ButtonStyleButton>(bouton('Transcrire 2 pages')).onPressed, isNotNull, reason: 'rien bloqué');
  });

  testWidgets('US-82 CA-8 : chaque photo se lit avec son numéro et propose « Avancer » et « Reculer »', (tester) async {
    galerie = [photo(), photo(), photo()];
    await ouvrirFiche(tester);
    await choisirPhotos(tester);
    final milieu = tester.getSemantics(find.bySemanticsLabel('Page 2 sur 3'));
    final actions = milieu.getSemanticsData().customSemanticsActionIds ?? const [];
    expect(actions, hasLength(3), reason: 'Avancer, Reculer, Retirer');
  });

  testWidgets('US-82 CA-5 : le texte transcrit se voit mis en forme, les passages illisibles surlignés en ambre', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: const EcranRessource(
          titre: 'Le Lean Canvas',
          detail: 'Photos · 2 sections',
          contenu:
              '# Le Lean Canvas\n- **Problème** : trois au plus.\n\n| Bloc | Rôle |\n|---|---|\n| 1 | Problème |\n'
              'Quand [illisible] et […]',
        ),
      ),
    );
    expect(find.text('Photos · 2 sections'), findsOneWidget);
    expect(find.text('Le Lean Canvas'), findsNWidgets(2), reason: 'la barre et le titre du texte');
    expect(find.text('Rôle'), findsOneWidget, reason: 'un tableau, sans sa ligne de tirets');
    expect(find.textContaining('---'), findsNothing);
    final marques = <String>[];
    for (final e in find.byType(RichText).evaluate()) {
      (e.widget as RichText).text.visitChildren((span) {
        if (span is TextSpan && span.style?.backgroundColor == CouleursStrata.ambre) marques.add(span.text!);
        return true;
      });
    }
    expect(marques, ['[illisible]', '[…]']);
  });
}

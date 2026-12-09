// US-34 : la section « Sauvegarde des données » de Paramètres (maquette « Sauvegarde », version 2, variante A).
// Base dans un fichier sur le PC ; le sélecteur d'Android est remplacé par des doublures.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_parametres.dart';
import 'package:strata/donnees/sauvegarde.dart';
import 'package:strata/ecrans/parametres.dart';
import 'package:strata/ecrans/selecteur_fichier.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';

final maintenant = DateTime(2026, 12, 2, 11, 7);

void main() {
  sqfliteFfiInit();
  final fabrique = databaseFactoryFfiNoIsolate;
  late Directory dossier;
  late Database base;

  setUp(() async {
    dossier = await Directory.systemTemp.createTemp('strata-ecran-sauvegarde');
    base = await ouvrirBase(fabrique: fabrique, chemin: p.join(dossier.path, 'strata.db'));
    await DepotCours(base).creer(nom: 'Machine learning');
  });
  tearDown(() async {
    if (base.isOpen) await base.close();
    await dossier.delete(recursive: true);
  });

  /// Ce que la doublure du sélecteur a reçu à enregistrer ; [accepter] : l'apprenant choisit un dossier.
  final enregistres = <(String, Uint8List)>[];
  var accepter = true;
  FichierChoisi? aChoisir;
  final remplaces = <ContenuSauvegarde>[];

  Future<void> ouvrir(WidgetTester tester) async {
    enregistres.clear();
    remplaces.clear();
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranParametres(
          depotCle: DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice()),
          depotParametres: DepotParametres(base),
          depotSauvegarde: DepotSauvegarde(base, fabrique: fabrique, horloge: () => maintenant),
          horloge: () => maintenant,
          enregistrer: (nom, octets) async {
            enregistres.add((nom, octets));
            return accepter;
          },
          choisir: () async => aChoisir,
          remplacer: (octets, contenu) async => remplaces.add(contenu),
        ),
      ),
    );
    await attendreBase(tester);
  }

  Finder cadre() => find.byKey(const ValueKey('cadre-sauvegarde'));
  Finder dansCadre(Finder f) => find.descendant(of: cadre(), matching: f);

  /// Touche un bouton du cadre, puis attend que la copie, la lecture et l'écriture des fichiers (vraies
  /// entrées-sorties, hors du temps simulé des tests) aient abouti à ce que l'écran doit montrer (T-15) :
  /// « Sauvegarder », le fichier remis au partage et le rouet arrêté ; « Restaurer », la fenêtre ou le refus.
  Future<void> toucher(WidgetTester tester, String libelle) async {
    final b = bouton(libelle);
    await tester.ensureVisible(b.first);
    await tester.pumpAndSettle();
    await tester.tap(b.first);
    if (libelle == 'Sauvegarder') {
      await attendreQue(
        tester,
        () => enregistres.isNotEmpty && dansCadre(find.byType(CircularProgressIndicator)).evaluate().isEmpty,
        quoi: 'la copie remise au partage, rouet arrêté',
      );
    } else {
      await attendreQue(
        tester,
        () =>
            find.text('Remplacer vos données ?').evaluate().isNotEmpty ||
            find.byKey(const ValueKey('notification-erreur')).evaluate().isNotEmpty,
        quoi: 'la fenêtre « Remplacer vos données ? » ou le refus',
      );
    }
    await tester.pumpAndSettle();
  }

  testWidgets('US-34 CA-1 : une section « Sauvegarde des données », pastille ambre tant que jamais sauvegardé', (
    tester,
  ) async {
    await ouvrir(tester);
    expect(find.text('Sauvegarde des données'), findsOneWidget);
    expect(dansCadre(find.text('Copie de vos données')), findsOneWidget);
    expect(dansCadre(find.textContaining('La clé d’accès n’y est pas.')), findsOneWidget);
    expect(dansCadre(find.byKey(const ValueKey('pastille-ambre'))), findsOneWidget);
    expect(dansCadre(find.text('Jamais sauvegardées')), findsOneWidget);
    expect(dansCadre(bouton('Restaurer')), findsOneWidget);
    expect(dansCadre(bouton('Sauvegarder')), findsOneWidget);
    expect(tester.getSize(dansCadre(bouton('Sauvegarder'))).height, greaterThanOrEqualTo(48));
  });

  testWidgets('US-34 CA-2 : « Sauvegarder » envoie une copie datée, l’annonce, et la pastille passe au vert', (
    tester,
  ) async {
    accepter = true;
    await ouvrir(tester);
    await toucher(tester, 'Sauvegarder');
    final (nom, octets) = enregistres.single;
    expect(nom, 'strata-2026-12-02.db');
    expect(String.fromCharCodes(octets.take(15)), 'SQLite format 3');
    expect(find.text('Sauvegarde envoyée : strata-2026-12-02.db'), findsOneWidget);
    expect(dansCadre(find.text('Sauvegardées le 02/12')), findsOneWidget);
    expect(dansCadre(find.byKey(const ValueKey('pastille-verte'))), findsOneWidget);
  });

  testWidgets('US-34 CA-2 : le partage fermé sans choix, rien ne change, sans message', (tester) async {
    accepter = false;
    await ouvrir(tester);
    await toucher(tester, 'Sauvegarder');
    expect(enregistres, hasLength(1));
    expect(find.byType(SnackBar), findsNothing);
    expect(dansCadre(find.text('Jamais sauvegardées')), findsOneWidget);
    accepter = true;
  });

  testWidgets('US-34 CA-3 : une dernière sauvegarde de plus de 30 jours repasse à l’ambre', (tester) async {
    await base.update('parametres', {'date_sauvegarde': DateTime(2026, 10, 28, 9).toUtc().toIso8601String()});
    await ouvrir(tester);
    expect(dansCadre(find.text('Dernière sauvegarde il y a 35 jours')), findsOneWidget);
    expect(dansCadre(find.byKey(const ValueKey('pastille-ambre'))), findsOneWidget);
  });

  testWidgets('US-34 CA-4 : « Restaurer » compare le fichier aux données d’aujourd’hui, puis remplace', (tester) async {
    final octets = await tester.runAsync(
      () => DepotSauvegarde(base, fabrique: fabrique, horloge: () => DateTime(2026, 11, 28, 18)).copier(),
    );
    await DepotCours(base).creer(nom: 'Python');
    aChoisir = FichierChoisi('strata-2026-11-28.db', octets!);
    await ouvrir(tester);
    await toucher(tester, 'Restaurer');
    expect(find.text('Remplacer vos données ?'), findsOneWidget);
    final comparaison = find.byKey(const ValueKey('comparaison'));
    expect(find.descendant(of: comparaison, matching: find.text('strata-2026-11-28.db')), findsOneWidget);
    expect(find.descendant(of: comparaison, matching: find.text('samedi 28 novembre')), findsOneWidget);
    expect(find.descendant(of: comparaison, matching: find.text('1 cours, 0 carte, 0 séance')), findsOneWidget);
    expect(find.descendant(of: comparaison, matching: find.text('2 cours, 0 carte, 0 séance')), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: bouton('Restaurer')));
    await tester.pumpAndSettle();
    expect(remplaces.single.cours, 1);
  });

  testWidgets('US-34 CA-4 : « Annuler » dans la fenêtre ne remplace rien', (tester) async {
    final octets = await tester.runAsync(() => DepotSauvegarde(base, fabrique: fabrique).copier());
    aChoisir = FichierChoisi('strata-2026-11-28.db', octets!);
    await ouvrir(tester);
    await toucher(tester, 'Restaurer');
    await tester.tap(bouton('Annuler'));
    await attendreBase(tester);
    expect(remplaces, isEmpty);
  });

  testWidgets('US-34 CA-5 : un fichier qui n’est pas une sauvegarde est refusé en rouge, sans rien changer', (
    tester,
  ) async {
    aChoisir = FichierChoisi('notes.txt', Uint8List.fromList('Bonjour'.codeUnits));
    await ouvrir(tester);
    await toucher(tester, 'Restaurer');
    expect(find.text('Ce fichier n’est pas une sauvegarde de Strata. Rien n’a changé.'), findsOneWidget);
    expect(find.byKey(const ValueKey('notification-erreur')), findsOneWidget);
    expect(find.text('Remplacer vos données ?'), findsNothing);
    expect(remplaces, isEmpty);
  });

  testWidgets('US-34 CA-8 : dans le cadre du plafond, le crayon ne touche plus la valeur', (tester) async {
    await ouvrir(tester);
    final plafond = find.byKey(const ValueKey('cadre-plafond'));
    final valeur = tester.getRect(find.descendant(of: plafond, matching: find.text('30')));
    final crayon = tester.getRect(find.descendant(of: plafond, matching: find.byIcon(Icons.edit_outlined)));
    expect(crayon.left - valeur.right, greaterThanOrEqualTo(8));
  });
}

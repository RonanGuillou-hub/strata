// US-41 : signaler un problème, avec une capture de l'écran, par la messagerie du téléphone.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/signalement.dart';
import 'package:strata/ecrans/notification.dart';
import 'package:strata/ecrans/signalement.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';

/// Une image PNG d'un pixel, à la place d'une vraie capture.
final pixel = Uint8List.fromList(
  base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=='),
);
const cleClaude = 'sk-ant-api03-essai-0000-AB12';

void main() {
  sqfliteFfiInit();
  late Database base;
  late CoffreMemoire coffre;
  late List<MessageSignalement> envoyes;
  late int captures;
  late Signalement signalement;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    coffre = CoffreMemoire();
    envoyes = [];
    captures = 0;
    signalement = Signalement(
      adresse: 'retour@exemple.fr',
      capturer: () async {
        captures++;
        return pixel;
      },
      version: () async => 'Strata 1.0.0 (3)',
      appareil: () async => 'Android 15, samsung SM-A556B',
      envoyer: (m) async => envoyes.add(m),
    );
  });
  tearDown(() => base.close());

  Future<void> lancer(WidgetTester tester, {bool avecSignalement = true}) async {
    await tester.pumpWidget(
      StrataApp(
        base: base,
        coffre: coffre,
        verificateur: VerificateurFactice(),
        signalement: avecSignalement ? signalement : null,
      ),
    );
    await attendreBase(tester);
  }

  final drapeau = find.byTooltip('Signaler');

  /// Lance l'application et appuie sur le drapeau de l'accueil.
  Future<void> ouvrirVolet(WidgetTester tester) async {
    await lancer(tester);
    await tester.tap(drapeau);
    await tester.pumpAndSettle();
  }

  testWidgets('US-41 CA-5 : sans adresse fixée à la construction, pas de drapeau « Signaler »', (tester) async {
    await lancer(tester, avecSignalement: false);
    expect(drapeau, findsNothing);
    await tester.tap(find.byTooltip('Paramètres'));
    await attendreBase(tester);
    expect(drapeau, findsNothing);
  });

  testWidgets('US-41 CA-1 : le drapeau, à droite de la barre du haut, ouvre le volet ; plus de bouton dans À propos', (
    tester,
  ) async {
    await lancer(tester);
    final barre = find.byType(AppBar);
    expect(find.descendant(of: barre, matching: drapeau), findsOneWidget);
    expect(
      tester.getCenter(drapeau).dx,
      greaterThan(tester.getCenter(find.byTooltip('Paramètres')).dx),
      reason: 'tout à droite, après la roue dentée',
    );
    await tester.tap(drapeau);
    await tester.pumpAndSettle();
    expect(find.byType(VoletSignalement), findsOneWidget);
    expect(find.text('Signaler un problème'), findsOneWidget);
    Navigator.of(tester.element(find.byType(VoletSignalement))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Paramètres'));
    await attendreBase(tester);
    expect(find.descendant(of: find.byType(AppBar), matching: drapeau), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    await deplier(tester, 'À propos');
    expect(find.text('Licences'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Signaler'), findsNothing);
  });

  testWidgets('US-41 CA-3 : le drapeau capture l’écran ouvert, en aperçu, « Joindre la capture » coché', (
    tester,
  ) async {
    await lancer(tester);
    await tester.tap(find.byTooltip('Paramètres'));
    await attendreBase(tester);
    expect(captures, 0, reason: 'ouvrir un écran ne capture rien');
    await tester.tap(drapeau);
    await tester.pumpAndSettle();
    expect(captures, 1);
    expect(signalement.ecranCapture, 'Paramètres');
    expect(find.byKey(const ValueKey('apercu-capture')), findsOneWidget);
    expect(tester.widget<CheckboxListTile>(find.byKey(const ValueKey('joindre-capture'))).value, isTrue);
  });

  testWidgets('US-41 CA-4 : « Envoyer » ouvre la messagerie : destinataire, objet, message prérempli, capture', (
    tester,
  ) async {
    await ouvrirVolet(tester);
    await tester.tap(bouton('Envoyer'));
    await tester.pumpAndSettle();
    final m = envoyes.single;
    expect(m.destinataire, 'retour@exemple.fr');
    expect(m.objet, 'Strata 1.0.0 (3) : signalement');
    expect(m.corps, startsWith('Décrivez le problème ici'));
    expect(m.corps, contains('Strata 1.0.0 (3)'));
    expect(m.corps, contains('Service d’IA : aucune clé'));
    expect(m.corps, contains('Android 15, samsung SM-A556B'));
    expect(m.corps, contains('Écran : Accueil'));
    expect(m.corps, contains('Dernière erreur de génération : aucune'));
    expect(m.capture, pixel);
    expect(find.byType(VoletSignalement), findsNothing, reason: 'le volet se ferme');
  });

  testWidgets('US-41 CA-4 : décochée, la capture ne part pas', (tester) async {
    await ouvrirVolet(tester);
    await tester.tap(find.byKey(const ValueKey('joindre-capture')));
    await tester.pump();
    await tester.tap(bouton('Envoyer'));
    await tester.pumpAndSettle();
    expect(envoyes.single.capture, isNull);
  });

  testWidgets('US-41 CA-6 : avec une clé enregistrée, le message dit le service et le modèle, jamais la clé', (
    tester,
  ) async {
    await DepotCle(coffre: coffre, base: base, verificateur: VerificateurFactice()).enregistrer(cleClaude);
    await ouvrirVolet(tester);
    await tester.tap(bouton('Envoyer'));
    await tester.pumpAndSettle();
    final m = envoyes.single;
    expect(m.corps, contains('Service d’IA : Claude, modèle '));
    expect('${m.objet}${m.corps}', isNot(contains(cleClaude)));
    expect('${m.objet}${m.corps}', isNot(contains('AB12')));
  });

  testWidgets('US-41 CA-7 : le lecteur d’écran dit l’écran capturé, et si la capture est jointe', (tester) async {
    await ouvrirVolet(tester);
    expect(find.bySemanticsLabel('Capture de l’écran Accueil, jointe'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('joindre-capture')));
    await tester.pump();
    expect(find.bySemanticsLabel('Capture de l’écran Accueil, non jointe'), findsOneWidget);
  });

  testWidgets('US-41 CA-2 : une notification rouge d’erreur porte « Signaler », qui ouvre le même volet', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, enfant) => PorteSignalement(signalement: signalement, child: enfant!),
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                TextButton(
                  onPressed: () => signaler(context, 'La sauvegarde a échoué', nature: NatureNotification.erreur),
                  child: const Text('erreur'),
                ),
                TextButton(onPressed: () => signaler(context, 'Enregistré'), child: const Text('réussite')),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('réussite'));
    await tester.pump();
    expect(find.text('Signaler'), findsNothing, reason: 'seulement sur une erreur');
    await tester.tap(find.text('erreur'));
    await tester.pumpAndSettle();
    expect(captures, 1, reason: 'la capture de l’écran de l’erreur');
    await tester.tap(bouton('Signaler'));
    await tester.pumpAndSettle();
    expect(find.byType(VoletSignalement), findsOneWidget);
  });
}

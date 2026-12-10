// US-21 : saisir et vérifier la clé d'accès, côté écrans (Paramètres, ouvert depuis l'accueil).
// Base en mémoire, coffre en mémoire, service simulé.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_parametres.dart';
import 'package:strata/donnees/echelle_mot.dart' show RythmeMots;
import 'package:strata/ecrans/parametres.dart';
import 'package:strata/ecrans/volet.dart';
import 'package:strata/theme/couleurs_strata.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';

const cleClaude = 'sk-ant-api03-essai-0000-AB12';
const cleMistral = 'mstrl_essai000000000000000CD34';

void main() {
  sqfliteFfiInit();
  late Database base;
  late CoffreMemoire coffre;
  late VerificateurFactice service;

  setUp(() async {
    PackageInfo.setMockInitialValues(
      appName: 'Strata',
      packageName: 'fr.strata.strata',
      version: '1.0.0',
      buildNumber: '3',
      buildSignature: '',
    );
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    coffre = CoffreMemoire();
    service = VerificateurFactice();
  });
  tearDown(() => base.close());

  DepotCle depot() => DepotCle(coffre: coffre, base: base, verificateur: service);

  /// Lance l'application et ouvre les paramètres par la roue dentée de l'accueil.
  Future<void> ouvrirParametres(WidgetTester tester) async {
    await tester.pumpWidget(StrataApp(base: base, coffre: coffre, verificateur: service));
    await attendreBase(tester);
    await tester.tap(find.byTooltip('Paramètres'));
    await attendreBase(tester);
  }

  Future<void> saisirEtEnregistrer(WidgetTester tester, String cle) async {
    await tester.enterText(find.byType(TextField), cle);
    await tester.pump();
    await tester.tap(find.byTooltip('Enregistrer'));
    await attendreBase(tester);
  }

  /// Revient en haut de Paramètres (depuis US-42, l'écran dépasse la hauteur de la fenêtre des tests).
  Future<void> enHaut(WidgetTester tester) async {
    await tester.drag(find.byType(ListView), const Offset(0, 3000));
    await tester.pumpAndSettle();
  }

  /// Fait défiler Paramètres jusqu'en bas, où est « À propos ».
  Future<void> enBas(WidgetTester tester) async {
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
  }

  testWidgets('US-42 CA-1 : « À propos », dernière section, donne la version et « Licences »', (tester) async {
    await ouvrirParametres(tester);
    await enBas(tester);
    expect(find.text('À propos'), findsOneWidget);
    expect(find.text('Strata 1.0.0 (3)'), findsOneWidget);
    final sections = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).toList();
    expect(sections.indexOf('À propos'), greaterThan(sections.indexOf('Génération des cartes')), reason: 'en dernier');
    expect(tester.widget(bouton('Licences')), isA<OutlinedButton>());
    await tester.ensureVisible(bouton('Licences'));
    await tester.pumpAndSettle();
    await tester.tap(bouton('Licences'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
  });

  testWidgets('US-44 CA-8 : « À propos » dit ce qui est envoyé, vérification des mises à jour comprise (US-42 CA-2)', (
    tester,
  ) async {
    await ouvrirParametres(tester);
    await enBas(tester);
    expect(
      find.text(
        'Pour générer les cartes, les sections de vos ressources sont envoyées au service d’IA de votre clé '
        '(Claude ou Mistral) ; pour « Approfondir », la carte, son éclaircissement et le texte de sa section. Le reste '
        '(cours, autres cartes, séances) ne quitte pas le téléphone, sauf vos sauvegardes, '
        'les rapports de plantage et la vérification des mises à jour, sans contenu.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('US-42 CA-3 : sans clé, une ligne sous le champ dit ce qui part vers le service', (tester) async {
    await ouvrirParametres(tester);
    final ligne = find.text(
      'Seules les sections de vos ressources, et les cartes que vous approfondissez, sont envoyées à ce service.',
    );
    expect(ligne, findsOneWidget);
    expect(tester.getRect(ligne).top, greaterThan(tester.getRect(find.byType(TextField)).bottom));
    await saisirEtEnregistrer(tester, cleClaude);
    expect(ligne, findsNothing, reason: 'clé enregistrée : seulement dans « À propos »');
  });

  testWidgets('T-13 CA-5 : sans réglage d’essai, pas de bouton « Planter » dans Paramètres', (tester) async {
    await ouvrirParametres(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('planter')), findsNothing);
    expect(find.text('Planter'), findsNothing);
  });

  testWidgets('US-21 ENF-05 : la touche « Valider » du clavier enregistre la clé', (tester) async {
    await ouvrirParametres(tester);
    await tester.enterText(find.byType(TextField), cleClaude);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await attendreBase(tester);
    expect(find.text('Claude · Anthropic'), findsOneWidget);
  });

  testWidgets('US-22 ENF-05 : la touche « Valider » du clavier enregistre le plafond', (tester) async {
    await ouvrirParametres(tester);
    final cadre = find.byKey(const ValueKey('cadre-plafond'));
    await tester.tap(cadre);
    await tester.pump();
    await tester.enterText(find.descendant(of: cadre, matching: find.byType(TextField)), '25');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await attendreBase(tester);
    expect((await base.query('parametres')).single['plafond_cartes'], 25);
  });

  /// Le cadre de la clé : un appui l'ouvre pour la remplacer.
  Finder cadreCle() => find.byKey(const ValueKey('cadre-cle'));

  /// Dans un cadre de réglage ouvert : coche pleine pour enregistrer, croix à contour pour annuler, sans texte.
  void verifierBoutonsDeReglage(WidgetTester tester) {
    IconButton porteur(String bulle) =>
        tester.widget<IconButton>(find.ancestor(of: find.byTooltip(bulle), matching: find.byType(IconButton)).first);
    expect(find.byTooltip('Enregistrer'), findsOneWidget);
    expect(find.byTooltip('Annuler'), findsOneWidget);
    expect((porteur('Enregistrer').icon as Icon).icon, Icons.check);
    expect((porteur('Annuler').icon as Icon).icon, Icons.close);
    expect(porteur('Enregistrer').style?.backgroundColor?.resolve({}), CouleursStrata.marine);
    expect(porteur('Annuler').style?.side?.resolve({})?.color, CouleursStrata.marine);
    expect(find.text('Enregistrer'), findsNothing, reason: 'pas de libellé dans les cadres de réglages');
    expect(find.text('Annuler'), findsNothing);
  }

  testWidgets(
    'US-21 CA-1 : la roue dentée ouvre les paramètres ; une clé enregistrée s’affiche dans son cadre, un bandeau vert le confirme',
    (tester) async {
      await ouvrirParametres(tester);
      expect(find.byType(EcranParametres), findsOneWidget);
      expect(
        find.text('Collez votre clé d’API IA'),
        findsOneWidget,
        reason: 'sans clé, le cadre est ouvert ; champ neutre',
      );
      expect(find.byTooltip('Annuler'), findsNothing, reason: 'rien à annuler sans clé');
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
        isFalse,
        reason: 'pas de clavier imposé',
      );

      await saisirEtEnregistrer(tester, cleClaude);
      expect(find.byType(TextField), findsNothing, reason: 'cadre refermé');
      expect(find.text('Claude · Anthropic'), findsOneWidget, reason: 'fournisseur reconnu');
      expect(find.textContaining('Vérifiée le'), findsOneWidget);
      expect(coffre.contenu.values.join(), contains(cleClaude));
      final notification = tester.widget<SnackBar>(find.byKey(const ValueKey('notification-confirmation')));
      expect(notification.backgroundColor, CouleursStrata.vertVif, reason: 'bandeau vert de confirmation');
      expect(notification.behavior, SnackBarBehavior.floating);
      expect(find.text('Clé vérifiée et enregistrée.'), findsOneWidget);
    },
  );

  testWidgets('US-21 CA-2 : une clé enregistrée ne montre que ses 4 derniers caractères', (tester) async {
    await depot().enregistrer(cleMistral);
    await ouvrirParametres(tester);
    expect(find.text('Mistral AI'), findsOneWidget);
    expect(find.text('•••• •••• CD34'), findsOneWidget);
    expect(find.textContaining('mstrl_essai'), findsNothing, reason: 'jamais la clé en entier');
  });

  testWidgets('US-21 CA-3 : une clé refusée est signalée, l’ancienne reste en place', (tester) async {
    await depot().enregistrer(cleClaude);
    service.reponse = ReponseService.refusee;
    await ouvrirParametres(tester);
    await tester.tap(cadreCle());
    await tester.pump();
    expect(find.text('Remplacer la clé •••• AB12'), findsOneWidget);

    await saisirEtEnregistrer(tester, cleMistral);
    expect(find.textContaining('Mistral refuse cette clé.'), findsOneWidget);
    expect(find.textContaining('(•••• AB12) reste en place'), findsOneWidget, reason: 'rappel de la clé actuelle');

    await tester.tap(find.byTooltip('Annuler'));
    await tester.pump();
    expect(find.text('•••• •••• AB12'), findsOneWidget, reason: 'retour au cadre de l’ancienne clé');
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('US-21 CA-3 : une clé sans préfixe connu est refusée, avec les deux préfixes attendus', (tester) async {
    await ouvrirParametres(tester);
    await saisirEtEnregistrer(tester, 'sk-proj-essai-0000');
    expect(
      find.text(
        'Clé non reconnue : une clé Claude commence par « sk-ant- », une clé Mistral par « mstrl_ » ou '
        'compte 32 lettres et chiffres.',
      ),
      findsOneWidget,
    );
    expect(service.appels, isEmpty);
    expect(coffre.contenu, isEmpty);
  });

  testWidgets('US-21 CA-2 : une clé Mistral est reconnue d’après la clé, même sans connexion', (tester) async {
    service.reponse = ReponseService.injoignable;
    await depot().enregistrer(cleMistral);
    await ouvrirParametres(tester);
    expect(find.text('Mistral AI'), findsOneWidget);
    expect(find.text('reconnu d’après la clé'), findsOneWidget);
  });

  testWidgets('US-21 CA-4 : sans connexion, la clé est enregistrée non vérifiée, puis revérifiée à la réouverture', (
    tester,
  ) async {
    service.reponse = ReponseService.injoignable;
    await ouvrirParametres(tester);
    await saisirEtEnregistrer(tester, cleClaude);
    expect(find.text('Non vérifiée : pas de connexion'), findsOneWidget);
    expect(
      find.textContaining('sans vérification'),
      findsOneWidget,
      reason: 'message signalant l’absence de vérification',
    );
    expect(
      tester.widget<SnackBar>(find.byKey(const ValueKey('notification-avertissement'))).backgroundColor,
      CouleursStrata.ambre,
      reason: 'avertissement, pas un succès',
    );
    expect(bouton('Vérifier'), findsNothing, reason: 'pas de bouton : la vérification se refait seule');

    service.reponse = ReponseService.acceptee;
    Navigator.of(tester.element(find.byType(EcranParametres))).pop();
    await attendreBase(tester);
    await tester.tap(find.byTooltip('Paramètres'));
    await attendreBase(tester);
    expect(find.textContaining('Vérifiée le'), findsOneWidget, reason: 'revérifiée à l’ouverture');
  });

  testWidgets('US-21 CA-4 : une clé déjà vérifiée n’est pas revérifiée à chaque ouverture', (tester) async {
    await depot().enregistrer(cleClaude);
    service.appels.clear();
    await ouvrirParametres(tester);
    expect(service.appels, isEmpty);
  });

  testWidgets('US-21 CA-5 : un appui sur le cadre, une nouvelle clé valide : seule la nouvelle est montrée', (
    tester,
  ) async {
    await depot().enregistrer(cleClaude);
    await ouvrirParametres(tester);
    await tester.tap(cadreCle());
    await tester.pump();
    await saisirEtEnregistrer(tester, cleMistral);
    expect(find.text('•••• •••• CD34'), findsOneWidget);
    expect(find.text('•••• •••• AB12'), findsNothing);
  });

  testWidgets('US-21 CA-6 : sans clé, l’application s’ouvre et rien ne la demande', (tester) async {
    await tester.pumpWidget(StrataApp(base: base, coffre: coffre, verificateur: service));
    await attendreBase(tester);
    expect(find.text('Apprendre par étapes'), findsOneWidget, reason: 'accueil normal');
    expect(find.byType(EcranParametres), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    expect(service.appels, isEmpty);
  });

  testWidgets('US-21 CA-7 : en lecture, aucun bouton, un crayon ; ouvert, les boutons sans texte des réglages', (
    tester,
  ) async {
    await depot().enregistrer(cleClaude);
    await ouvrirParametres(tester);
    // Dans les cadres de réglages ; le cadre de la sauvegarde (US-34) a ses deux boutons d'action.
    for (final cadre in [cadreCle(), find.byKey(const ValueKey('cadre-plafond'))]) {
      final boutons = find.descendant(of: cadre, matching: find.byWidgetPredicate((w) => w is ButtonStyleButton));
      expect(boutons, findsNothing, reason: 'aucun bouton en lecture (hors retour de la barre du haut)');
    }
    expect(find.descendant(of: cadreCle(), matching: find.byIcon(Icons.edit_outlined)), findsOneWidget);

    await tester.tap(cadreCle());
    await tester.pump();
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
      reason: 'curseur dans le champ',
    );
    verifierBoutonsDeReglage(tester);
    final lien = find.text('Où trouver ma clé ?');
    expect(
      tester.getTopLeft(lien).dy,
      lessThan(tester.getTopLeft(find.byType(TextField)).dy),
      reason: 'lien au-dessus',
    );

    await tester.tap(lien);
    await tester.pumpAndSettle();
    expect(find.textContaining('console.anthropic.com'), findsOneWidget);
    expect(find.textContaining('console.mistral.ai'), findsOneWidget);
  });

  Finder cadrePlafond() => find.byKey(const ValueKey('cadre-plafond'));
  Finder champPlafond() => find.descendant(of: cadrePlafond(), matching: find.byType(TextField));
  Future<int> plafondEnBase() async =>
      (await base.query('parametres', columns: ['plafond_cartes'])).single['plafond_cartes']! as int;
  Future<void> ouvrirPlafond(WidgetTester tester) async {
    await tester.tap(cadrePlafond());
    await tester.pump();
  }

  testWidgets('US-22 CA-1 : le plafond vaut 30 au départ, dans son cadre, avec un crayon', (tester) async {
    await ouvrirParametres(tester);
    expect(find.descendant(of: cadrePlafond(), matching: find.text('Plafond de cartes par module')), findsOneWidget);
    expect(find.descendant(of: cadrePlafond(), matching: find.text('30')), findsOneWidget);
    expect(find.descendant(of: cadrePlafond(), matching: find.byIcon(Icons.edit_outlined)), findsOneWidget);
  });

  testWidgets('US-22 CA-2 : ouvert, curseur dans le champ ; « − » et « + » de 1, sans sortir de 5 à 100', (
    tester,
  ) async {
    await ouvrirParametres(tester);
    await ouvrirPlafond(tester);
    final edition = find.descendant(of: champPlafond(), matching: find.byType(EditableText));
    expect(tester.widget<EditableText>(edition).focusNode.hasFocus, isTrue, reason: 'curseur dans le champ');
    expect(tester.widget<TextField>(champPlafond()).keyboardType, TextInputType.number);

    await tester.tap(find.byTooltip('Plus'));
    await tester.pump();
    expect(find.descendant(of: champPlafond(), matching: find.text('31')), findsOneWidget);
    await tester.tap(find.byTooltip('Moins'));
    await tester.tap(find.byTooltip('Moins'));
    await tester.pump();
    expect(find.descendant(of: champPlafond(), matching: find.text('29')), findsOneWidget);

    IconButton signe(String bulle) =>
        tester.widget<IconButton>(find.ancestor(of: find.byTooltip(bulle), matching: find.byType(IconButton)).first);
    await tester.enterText(champPlafond(), '100');
    await tester.pump();
    expect(signe('Plus').onPressed, isNull, reason: 'borne haute');
    await tester.enterText(champPlafond(), '5');
    await tester.pump();
    expect(signe('Moins').onPressed, isNull, reason: 'borne basse');
  });

  testWidgets('US-22 CA-2 : une valeur hors de 5 à 100 tapée au clavier est refusée', (tester) async {
    await ouvrirParametres(tester);
    await ouvrirPlafond(tester);
    await tester.enterText(champPlafond(), '150');
    await tester.pump();
    await tester.ensureVisible(find.descendant(of: cadrePlafond(), matching: find.byTooltip('Enregistrer')));
    await tester.pump();
    await tester.tap(find.descendant(of: cadrePlafond(), matching: find.byTooltip('Enregistrer')));
    await attendreBase(tester);
    expect(find.text('Choisissez un nombre de 5 à 100.'), findsOneWidget);
    expect(await plafondEnBase(), 30);
    expect(champPlafond(), findsOneWidget, reason: 'le cadre reste ouvert pour corriger');
  });

  testWidgets('US-22 CA-3 : « Enregistrer » écrit la valeur, referme le cadre, et un bandeau vert le confirme', (
    tester,
  ) async {
    await ouvrirParametres(tester);
    await ouvrirPlafond(tester);
    await tester.enterText(champPlafond(), '20');
    await tester.pump();
    await tester.ensureVisible(find.descendant(of: cadrePlafond(), matching: find.byTooltip('Enregistrer')));
    await tester.pump();
    await tester.tap(find.descendant(of: cadrePlafond(), matching: find.byTooltip('Enregistrer')));
    await attendreBase(tester);
    await enHaut(tester);
    expect(await plafondEnBase(), 20);
    expect(champPlafond(), findsNothing, reason: 'cadre refermé');
    expect(find.descendant(of: cadrePlafond(), matching: find.text('20')), findsOneWidget);
    expect(find.text('Plafond enregistré : 20 cartes par module.'), findsOneWidget);
    expect(
      tester.widget<SnackBar>(find.byKey(const ValueKey('notification-confirmation'))).backgroundColor,
      CouleursStrata.vertVif,
    );

    // Valeur retrouvée en rouvrant l'écran : elle est relue dans la base.
    Navigator.of(tester.element(find.byType(EcranParametres))).pop();
    await attendreBase(tester);
    await tester.tap(find.byTooltip('Paramètres'));
    await attendreBase(tester);
    expect(find.descendant(of: cadrePlafond(), matching: find.text('20')), findsOneWidget);
  });

  testWidgets('US-22 CA-3 : « Annuler » rend la valeur d’avant', (tester) async {
    await ouvrirParametres(tester);
    await ouvrirPlafond(tester);
    await tester.enterText(champPlafond(), '42');
    await tester.pump();
    await tester.ensureVisible(find.descendant(of: cadrePlafond(), matching: find.byTooltip('Annuler')));
    await tester.pump();
    await tester.tap(find.descendant(of: cadrePlafond(), matching: find.byTooltip('Annuler')));
    await tester.pump();
    await enHaut(tester);
    expect(champPlafond(), findsNothing);
    expect(find.descendant(of: cadrePlafond(), matching: find.text('30')), findsOneWidget);
    expect(await plafondEnBase(), 30);
  });

  testWidgets('US-22 CA-4 : seuls la clé (et son modèle, US-39) et le plafond se règlent ; pas les autres valeurs', (
    tester,
  ) async {
    await depot().enregistrer(cleClaude);
    await ouvrirParametres(tester);
    expect(find.byIcon(Icons.edit_outlined), findsNWidgets(2), reason: 'deux réglages modifiables');
    expect(find.textContaining('par séance'), findsNothing);
  });

  testWidgets('US-22 CA-5 : un cadre ouvert estompe l’autre, qui ne s’ouvre pas ; boutons sans texte', (tester) async {
    await depot().enregistrer(cleClaude);
    await ouvrirParametres(tester);
    await ouvrirPlafond(tester);
    verifierBoutonsDeReglage(tester);
    await tester.tap(cadreCle(), warnIfMissed: false);
    await tester.pump();
    expect(find.text('Remplacer la clé •••• AB12'), findsNothing, reason: 'la clé ne s’ouvre pas');
    final estompe = tester.widget<Opacity>(find.ancestor(of: cadreCle(), matching: find.byType(Opacity)).first);
    expect(estompe.opacity, lessThan(1));

    await tester.tap(find.byTooltip('Annuler'));
    await tester.pump();
    await tester.tap(cadreCle());
    await tester.pump();
    expect(find.text('Remplacer la clé •••• AB12'), findsOneWidget);
    // Le cadre de la clé ouvert, avec les modèles (US-39), pousse le plafond plus bas.
    await tester.dragUntilVisible(cadrePlafond(), find.byType(ListView), const Offset(0, -200));
    await tester.tap(cadrePlafond(), warnIfMissed: false);
    await tester.pump();
    expect(champPlafond(), findsNothing, reason: 'le plafond ne s’ouvre pas pendant que la clé est ouverte');
  });

  testWidgets('US-21 CA-7 : la charte des boutons est réglée dans le thème : plein marine, contour marine', (
    tester,
  ) async {
    await ouvrirParametres(tester);
    final theme = Theme.of(tester.element(find.byType(EcranParametres)));
    expect(theme.filledButtonTheme.style?.backgroundColor?.resolve({}), CouleursStrata.marine);
    expect(theme.outlinedButtonTheme.style?.side?.resolve({})?.color, CouleursStrata.marine);
    expect(theme.outlinedButtonTheme.style?.foregroundColor?.resolve({}), CouleursStrata.marine);
  });

  Finder dansCle(Finder f) => find.descendant(of: cadreCle(), matching: f);

  testWidgets('US-39 CA-1 : le cadre de la clé montre aussi le modèle en cours, sous un seul crayon', (tester) async {
    await depot().enregistrer(cleClaude);
    await ouvrirParametres(tester);
    expect(dansCle(find.text('Modèle')), findsOneWidget);
    expect(dansCle(find.text('Opus 5.5')), findsOneWidget);
    expect(dansCle(find.byIcon(Icons.edit_outlined)), findsOneWidget);
  });

  testWidgets(
    'US-39 CA-2 : sous la clé, « Modèle » ouvre le volet des modèles ; le choix est gardé et annoncé (CA-3)',
    (tester) async {
      await depot().enregistrer(cleClaude);
      await ouvrirParametres(tester);
      await tester.tap(cadreCle());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ligne-modele')));
      await tester.pumpAndSettle();
      for (final (nom, mot) in [
        ('Opus 5.5', 'Meilleure qualité'),
        ('Sonnet 5.5', 'Équilibré'),
        ('Haiku 5.5', 'Économique'),
      ]) {
        final choix = find.widgetWithText(ChoixVolet, nom);
        expect(
          find.descendant(of: choix, matching: find.text(mot)),
          findsOneWidget,
          reason: nom,
        );
      }
      expect(
        find.descendant(of: find.widgetWithText(ChoixVolet, 'Opus 5.5'), matching: find.byIcon(Icons.check)),
        findsOneWidget,
        reason: 'le modèle en cours est coché',
      );
      await tester.tap(find.widgetWithText(ChoixVolet, 'Sonnet 5.5'));
      await attendreBase(tester);
      expect(find.text('Modèle : Sonnet 5.5'), findsOneWidget);
      expect(find.byType(ChoixVolet), findsNothing, reason: 'le volet se referme');
      expect(dansCle(find.text('Sonnet 5.5')), findsOneWidget);
      expect(await DepotParametres(base).modele(Fournisseur.claude), 'claude-sonnet-5-5');
    },
  );

  testWidgets('US-39 CA-2 : avec une clé Mistral, les modèles de Mistral', (tester) async {
    await depot().enregistrer(cleMistral);
    await ouvrirParametres(tester);
    expect(dansCle(find.text('Large')), findsOneWidget);
    await tester.tap(cadreCle());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ligne-modele')));
    await tester.pumpAndSettle();
    for (final nom in ['Large', 'Medium', 'Small']) {
      expect(find.widgetWithText(ChoixVolet, nom), findsOneWidget, reason: nom);
    }
  });

  testWidgets('US-39 CA-2 : pendant la saisie d’une autre clé, plus de modèle de l’ancienne ; le service est nommé', (
    tester,
  ) async {
    await depot().enregistrer(cleClaude);
    await ouvrirParametres(tester);
    await tester.tap(cadreCle());
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ligne-modele')), findsOneWidget);
    await tester.enterText(find.byType(TextField), cleMistral);
    await tester.pump();
    expect(find.byKey(const ValueKey('ligne-modele')), findsNothing);
    expect(find.textContaining('Clé Mistral reconnue.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(find.byKey(const ValueKey('ligne-modele')), findsOneWidget);
  });

  testWidgets('US-59 CA-2 : « Rythme des mots », Normal au départ ; un choix est enregistré, « Annuler » le remet', (
    tester,
  ) async {
    await ouvrirParametres(tester);
    final ligne = find.byKey(const ValueKey('reglage-Rythme des mots'));
    await tester.scrollUntilVisible(ligne, 100, scrollable: find.byType(Scrollable).first);
    expect(find.descendant(of: ligne, matching: find.text('Normal')), findsOneWidget);
    await tester.ensureVisible(ligne);
    await tester.pumpAndSettle();
    await tester.tap(ligne);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rapide'));
    await attendreBase(tester);
    expect(await DepotParametres(base).rythmeMots(), RythmeMots.rapide);
    expect(find.descendant(of: ligne, matching: find.text('Rapide')), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await attendreBase(tester);
    expect(await DepotParametres(base).rythmeMots(), RythmeMots.normal);
  });

  testWidgets('US-39 CA-1 : sans clé, pas de modèle', (tester) async {
    await ouvrirParametres(tester);
    expect(find.text('Modèle'), findsNothing);
  });

  testWidgets('US-39 CA-7 : le lecteur d’écran lit « Modèle, Opus 5.5 »', (tester) async {
    final semantique = tester.ensureSemantics();
    await depot().enregistrer(cleClaude);
    await ouvrirParametres(tester);
    expect(find.bySemanticsLabel('Modèle, Opus 5.5'), findsOneWidget);
    semantique.dispose();
  });
}

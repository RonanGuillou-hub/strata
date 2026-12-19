// US-21 : saisir et vérifier la clé d'accès, côté écrans (Paramètres, ouvert depuis l'accueil).
// Base en mémoire, coffre en mémoire, service simulé.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/notes_version.dart';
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

  /// Avec une clé, elle est dans le bloc « Intelligence artificielle », replié (US-63 CA-4).
  Future<void> montrerLaCle(WidgetTester tester) async {
    if (coffre.contenu.isEmpty) return;
    await deplier(tester, 'Intelligence artificielle');
    await tester.pumpAndSettle();
  }

  /// Lance l'application et ouvre les paramètres par la roue dentée de l'accueil.
  Future<void> ouvrirParametres(WidgetTester tester) async {
    await tester.pumpWidget(StrataApp(base: base, coffre: coffre, verificateur: service));
    await attendreBase(tester);
    await tester.tap(find.byTooltip('Paramètres'));
    await attendreBase(tester);
    await montrerLaCle(tester);
  }

  Future<void> saisirEtEnregistrer(WidgetTester tester, String cle) async {
    await tester.enterText(find.byType(TextField), cle);
    await tester.pump();
    await tester.ensureVisible(find.byTooltip('Enregistrer'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Enregistrer'));
    await attendreBase(tester);
    await montrerLaCle(tester);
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
    double y(String cle) => tester.getTopLeft(find.byKey(ValueKey(cle))).dy;
    expect(y('bloc-À propos'), greaterThan(y('bloc-Apprentissage')), reason: 'en dernier');
    await deplier(tester, 'À propos');
    expect(find.text('Strata 1.0.0 (3)'), findsOneWidget, reason: 'déplié, la version reste (18/12)');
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
    await deplier(tester, 'À propos');
    expect(find.text(ceQuiEstEnvoye.first), findsNothing, reason: 'derrière « Vos données » (18/12)');
    await tester.ensureVisible(bouton('Vos données'));
    await tester.pumpAndSettle();
    await tester.tap(bouton('Vos données'));
    await tester.pumpAndSettle();
    for (final ligne in ceQuiEstEnvoye) {
      expect(find.text(ligne), findsOneWidget);
    }
    expect(find.textContaining('votre voix'), findsOneWidget, reason: 'US-65');
    expect(find.text('Le reste (cours, autres cartes, séances) ne le quitte pas.'), findsOneWidget);
  });

  testWidgets('US-42 CA-1 : « À propos » montre d’abord les nouveautés de la version installée', (tester) async {
    await ouvrirParametres(tester);
    await enBas(tester);
    await deplier(tester, 'À propos');
    // Les notes se lisent à part, dans les ressources de l'application : une vraie attente.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    expect(find.text('Nouveautés de cette version'), findsOneWidget);
    final premiere = (await tester.runAsync(lireNouveautes))!.first;
    expect(find.text(premiere), findsOneWidget);
    expect(find.textContaining('Installez-la'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Nouveautés de cette version')).dy,
      lessThan(tester.getTopLeft(bouton('Vos données')).dy),
    );
  });

  testWidgets('US-42 CA-3 : sans clé, une ligne sous le champ dit ce qui part vers le service', (tester) async {
    await ouvrirParametres(tester);
    final ligne = find.text(
      'Seules les sections de vos documents, et les cartes que vous faites approfondir ou expliquer, avec votre réponse, sont envoyées à ce service.',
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
    await montrerLaCle(tester);
    expect(find.text('Claude · Anthropic'), findsOneWidget);
  });

  /// Le cadre de la clé : un appui l'ouvre pour la remplacer.
  Finder cadreCle() => find.byKey(const ValueKey('cadre-cle'));

  Finder ligneModele() => find.byKey(const ValueKey('reglage-Qualité'));

  Future<void> ouvrirCle(WidgetTester tester) async {
    await tester.ensureVisible(cadreCle());
    await tester.pumpAndSettle();
    await tester.tap(cadreCle());
    await tester.pumpAndSettle();
  }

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
    await ouvrirCle(tester);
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
    await montrerLaCle(tester);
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
    await ouvrirCle(tester);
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
    final boutons = find.descendant(of: cadreCle(), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton));
    expect(boutons, findsNothing, reason: 'aucun bouton en lecture');
    expect(find.descendant(of: cadreCle(), matching: find.byIcon(Icons.edit_outlined)), findsOneWidget);

    await ouvrirCle(tester);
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

  Finder plafond() => find.byKey(const ValueKey('nombre-Cartes générées au maximum par module'));
  Future<int> plafondEnBase() async =>
      (await base.query('parametres', columns: ['plafond_cartes'])).single['plafond_cartes']! as int;

  testWidgets('US-22 CA-1 : le plafond vaut 30 au départ, réglé par « − » et « + »', (tester) async {
    await ouvrirParametres(tester);
    await tester.ensureVisible(plafond());
    expect(find.descendant(of: plafond(), matching: find.text('30')), findsOneWidget);
    expect(find.byTooltip('5 de plus'), findsOneWidget);
    expect(find.byTooltip('5 de moins'), findsOneWidget);
  });

  testWidgets('US-22 CA-2 : « − » et « + » de 5 en 5, sans sortir de 5 à 100', (tester) async {
    await DepotParametres(base).reglerPlafond(100);
    await ouvrirParametres(tester);
    await tester.ensureVisible(plafond());
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.add)).onPressed, isNull, reason: 'haut');
    await tester.pumpWidget(const SizedBox());
    await DepotParametres(base).reglerPlafond(5);
    await ouvrirParametres(tester);
    await tester.ensureVisible(plafond());
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.remove)).onPressed, isNull, reason: 'bas');
  });

  testWidgets('US-22 CA-3 : chaque appui enregistre la valeur, retrouvée en rouvrant l’écran', (tester) async {
    await ouvrirParametres(tester);
    await tester.ensureVisible(plafond());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('5 de plus'));
    await attendreBase(tester);
    expect(await plafondEnBase(), 35);
    Navigator.of(tester.element(find.byType(EcranParametres))).pop();
    await attendreBase(tester);
    await tester.tap(find.byTooltip('Paramètres'));
    await attendreBase(tester);
    expect(find.descendant(of: plafond(), matching: find.text('35')), findsOneWidget);
  });

  testWidgets('US-22 CA-4 : seuls la clé (et son modèle, US-39) et le plafond se règlent ; pas les autres valeurs', (
    tester,
  ) async {
    await depot().enregistrer(cleClaude);
    await ouvrirParametres(tester);
    expect(find.byIcon(Icons.edit_outlined), findsOneWidget, reason: 'la clé ; le reste a son « ▾ » ou son « + »');
    expect(find.textContaining('par séance'), findsNothing);
  });

  testWidgets('US-22 CA-5 : la clé ouverte estompe le reste, qui ne réagit pas ; boutons sans texte', (tester) async {
    await depot().enregistrer(cleClaude);
    await ouvrirParametres(tester);
    await ouvrirCle(tester);
    verifierBoutonsDeReglage(tester);
    final estompe = tester.widget<Opacity>(find.ancestor(of: plafond(), matching: find.byType(Opacity)).first);
    expect(estompe.opacity, lessThan(1));
    await tester.ensureVisible(plafond());
    await tester.tap(find.byTooltip('5 de plus'), warnIfMissed: false);
    await attendreBase(tester);
    expect(await plafondEnBase(), 30);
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

  testWidgets('US-39 CA-1 : sous la clé, le modèle en cours', (tester) async {
    await depot().enregistrer(cleClaude);
    await ouvrirParametres(tester);
    expect(ligneModele(), findsOneWidget);
    expect(
      find.descendant(of: ligneModele(), matching: find.text('Sonnet 5.5')),
      findsOneWidget,
      reason: 'Équilibré',
    );
    expect(dansCle(find.byIcon(Icons.edit_outlined)), findsOneWidget);
  });

  testWidgets(
    'US-39 CA-2 : sous la clé, « Intelligence artificielle » ouvre le volet des modèles ; le choix est gardé et annoncé (CA-3)',
    (tester) async {
      await depot().enregistrer(cleClaude);
      await ouvrirParametres(tester);
      await tester.ensureVisible(ligneModele());
      await tester.pumpAndSettle();
      await tester.tap(ligneModele());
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
        find.descendant(of: find.widgetWithText(ChoixVolet, 'Sonnet 5.5'), matching: find.byIcon(Icons.check)),
        findsOneWidget,
        reason: 'le modèle en cours est coché',
      );
      await tester.tap(find.widgetWithText(ChoixVolet, 'Opus 5.5'));
      await attendreBase(tester);
      expect(find.text('Qualité : Opus 5.5'), findsOneWidget);
      expect(find.byType(ChoixVolet), findsNothing, reason: 'le volet se referme');
      expect(find.descendant(of: ligneModele(), matching: find.text('Opus 5.5')), findsOneWidget);
      expect(await DepotParametres(base).modele(Fournisseur.claude), 'claude-opus-5-5');
    },
  );

  testWidgets('US-39 CA-2 : avec une clé Mistral, les modèles de Mistral', (tester) async {
    await depot().enregistrer(cleMistral);
    await ouvrirParametres(tester);
    expect(find.descendant(of: ligneModele(), matching: find.text('Medium')), findsOneWidget);
    await tester.ensureVisible(ligneModele());
    await tester.pumpAndSettle();
    await tester.tap(ligneModele());
    await tester.pumpAndSettle();
    for (final nom in ['Large', 'Medium', 'Small']) {
      expect(find.widgetWithText(ChoixVolet, nom), findsOneWidget, reason: nom);
    }
  });

  testWidgets(
    'US-39 CA-2 : pendant la saisie d’une autre clé, le modèle de l’ancienne s’estompe ; le service est nommé',
    (tester) async {
      await depot().enregistrer(cleClaude);
      await ouvrirParametres(tester);
      await ouvrirCle(tester);
      await tester.enterText(find.byType(TextField), cleMistral);
      await tester.pump();
      expect(find.textContaining('Clé Mistral reconnue.'), findsOneWidget);
      final estompe = tester.widget<Opacity>(find.ancestor(of: ligneModele(), matching: find.byType(Opacity)).first);
      expect(estompe.opacity, lessThan(1));
    },
  );

  testWidgets('US-59 CA-2 : « Rythme des mots », Normal au départ ; un choix est enregistré, « Annuler » le remet', (
    tester,
  ) async {
    await ouvrirParametres(tester);
    await deplier(tester, 'Apprentissage');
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
    expect(ligneModele(), findsNothing);
  });

  testWidgets('US-39 CA-7 : le lecteur d’écran lit « Qualité, Sonnet 5.5 »', (tester) async {
    final semantique = tester.ensureSemantics();
    await depot().enregistrer(cleClaude);
    await ouvrirParametres(tester);
    expect(find.bySemanticsLabel('Qualité, Sonnet 5.5'), findsOneWidget);
    semantique.dispose();
  });
}

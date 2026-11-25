// US-21 : saisir et vérifier la clé d'accès, côté écrans (Paramètres, ouvert depuis l'accueil).
// Base en mémoire, coffre en mémoire, service simulé.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/ecrans/parametres.dart';
import 'package:strata/theme/couleurs_strata.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';

const cleClaude = 'sk-ant-api03-essai-0000-AB12';
const cleMistral = 'essaiMistral000000000000000CD34';

void main() {
  sqfliteFfiInit();
  late Database base;
  late CoffreMemoire coffre;
  late VerificateurFactice service;

  setUp(() async {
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
    await tester.tap(bouton('Enregistrer'));
    await attendreBase(tester);
  }

  /// Le cadre de la clé : un appui l'ouvre pour la remplacer.
  Finder cadreCle() => find.byKey(const ValueKey('cadre-cle'));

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
      expect(bouton('Annuler'), findsNothing, reason: 'rien à annuler sans clé');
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
    expect(find.textContaining('essaiMistral'), findsNothing, reason: 'jamais la clé en entier');
  });

  testWidgets('US-21 CA-3 : une clé refusée est signalée, l’ancienne reste en place', (tester) async {
    await depot().enregistrer(cleClaude);
    service.reponse = ReponseService.refusee;
    await ouvrirParametres(tester);
    await tester.tap(cadreCle());
    await tester.pump();
    expect(find.text('Remplacer la clé •••• AB12'), findsOneWidget);

    await saisirEtEnregistrer(tester, cleMistral);
    expect(find.textContaining('Ni Claude ni Mistral n’accepte cette clé.'), findsOneWidget);
    expect(find.textContaining('(•••• AB12) reste en place'), findsOneWidget, reason: 'rappel de la clé actuelle');

    await tester.tap(bouton('Annuler'));
    await tester.pump();
    expect(find.text('•••• •••• AB12'), findsOneWidget, reason: 'retour au cadre de l’ancienne clé');
    expect(find.byType(TextField), findsNothing);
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

  testWidgets('US-21 CA-7 : en lecture, aucun bouton, un crayon ; ouvert, les boutons de la charte', (tester) async {
    await depot().enregistrer(cleClaude);
    await ouvrirParametres(tester);
    final boutons = find.descendant(
      of: find.byType(ListView),
      matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
    );
    expect(boutons, findsNothing, reason: 'aucun bouton en lecture (hors retour de la barre du haut)');
    expect(find.descendant(of: cadreCle(), matching: find.byIcon(Icons.edit_outlined)), findsOneWidget);

    await tester.tap(cadreCle());
    await tester.pump();
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
      reason: 'curseur dans le champ',
    );
    expect(tester.widget(bouton('Enregistrer')), isA<FilledButton>());
    expect(tester.widget(bouton('Annuler')), isA<OutlinedButton>());
    for (final libelle in ['Enregistrer', 'Annuler']) {
      expect(
        find.descendant(of: bouton(libelle), matching: find.byType(Icon)),
        findsOneWidget,
        reason: libelle,
      );
    }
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

  testWidgets('US-21 CA-7 : le plafond de cartes par module s’affiche dans son cadre, en lecture seule', (
    tester,
  ) async {
    await ouvrirParametres(tester);
    final cadre = find.byKey(const ValueKey('cadre-plafond'));
    expect(find.descendant(of: cadre, matching: find.text('Plafond de cartes par module')), findsOneWidget);
    expect(find.descendant(of: cadre, matching: find.text('30')), findsOneWidget);
    expect(
      find.descendant(of: cadre, matching: find.byIcon(Icons.edit_outlined)),
      findsNothing,
      reason: 'pas encore réglable',
    );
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
}

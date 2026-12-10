// US-21 : saisir et vérifier la clé d'accès au service d'IA, côté données (DepotCle, VerificateurHttp).
// Coffre en mémoire et service simulé : aucun appel réel, aucune vraie clé.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';

import '../aides/cle.dart';

const cleClaude = 'sk-ant-api03-essai-0000-AB12';
const cleMistral = 'mstrl_essai000000000000000CD34';

void main() {
  sqfliteFfiInit();
  late Database base;
  late CoffreMemoire coffre;
  late VerificateurFactice service;
  late DepotCle depot;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    coffre = CoffreMemoire();
    service = VerificateurFactice();
    depot = DepotCle(coffre: coffre, base: base, verificateur: service);
  });
  tearDown(() => base.close());

  Future<int> cleVerifiee() async =>
      (await base.query('parametres', columns: ['cle_verifiee'])).single['cle_verifiee']! as int;

  test('US-05 CA-6 : la génération obtient la clé entière et son fournisseur, ou rien sans clé', () async {
    expect(await depot.pourAppeler(), isNull);
    await depot.enregistrer('  mstrl_cle-de-mistral-1234 ');
    final cle = (await depot.pourAppeler())!;
    expect(cle.cle, 'mstrl_cle-de-mistral-1234');
    expect(cle.fournisseur, Fournisseur.mistral);
  });

  test('US-21 CA-1 : le fournisseur se reconnaît au début de la clé : « sk-ant- » Claude, « mstrl_ » Mistral', () {
    expect(fournisseurDeCle(cleClaude), Fournisseur.claude);
    expect(fournisseurDeCle(cleMistral), Fournisseur.mistral);
    expect(fournisseurDeCle('essaiEssaiEssaiEssaiEssaiEssai12'), Fournisseur.mistral, reason: '32 caractères');
    for (final autre in ['essaiEssaiEssaiEssaiEssaiEssai1', 'sk-proj-essai', 'AIzaEssai', 'essai', 'MSTRL_essai']) {
      expect(fournisseurDeCle(autre), isNull, reason: autre);
    }
  });

  test('US-21 CA-1 : une clé copiée avec un retour à la ligne ou une espace est enregistrée sans', () async {
    await depot.enregistrer(' essaiEssaiEssai\nEssaiEssaiEssai12 ');
    expect((await depot.pourAppeler())!.cle, 'essaiEssaiEssaiEssaiEssaiEssai12');
  });

  test('US-21 CA-3 : une clé sans préfixe connu est refusée tout de suite, sans appeler de service', () async {
    await depot.enregistrer(cleClaude);
    service.appels.clear();
    await expectLater(depot.enregistrer('sk-proj-essai-0000'), throwsA(isA<CleNonReconnue>()));
    expect(service.appels, isEmpty, reason: 'aucun appel');
    expect((await depot.lire())!.derniers, 'AB12', reason: 'l’ancienne reste');
  });

  test(
    'US-21 CA-1 : une clé vérifiée est conservée dans le coffre avec son fournisseur, jamais dans la base',
    () async {
      final enregistree = await depot.enregistrer('  $cleClaude  ');
      expect(service.appels.single, (
        cleClaude,
        Fournisseur.claude,
      ), reason: 'vérifiée auprès de Claude, espaces retirés');
      expect(enregistree.fournisseur, Fournisseur.claude);
      expect(enregistree.etat, EtatCle.verifiee);
      expect(coffre.contenu.values.join(), contains(cleClaude), reason: 'dans le coffre');

      // Aucune table de la base ne contient la clé.
      final tables = await base.rawQuery("SELECT name FROM sqlite_master WHERE type = 'table'");
      for (final t in tables) {
        final lignes = await base.query(t['name']! as String);
        expect(jsonEncode(lignes), isNot(contains('AB12')), reason: 'table ${t['name']}');
      }
      expect(await cleVerifiee(), 1);
    },
  );

  test('US-21 CA-1 : une clé Mistral est vérifiée auprès de Mistral', () async {
    final enregistree = await depot.enregistrer(cleMistral);
    expect(service.appels.single.$2, Fournisseur.mistral);
    expect(enregistree.fournisseur, Fournisseur.mistral);
  });

  test(
    'US-21 CA-2 : la clé relue ne montre que ses 4 derniers caractères, avec l’état et la date de vérification',
    () async {
      expect(await depot.lire(), isNull, reason: 'aucune clé au départ');
      final avant = DateTime.now().millisecondsSinceEpoch;
      await depot.enregistrer(cleClaude);
      final apres = DateTime.now().millisecondsSinceEpoch;
      final relue = (await depot.lire())!;
      expect(relue.derniers, 'AB12');
      expect(relue.masquee, '•••• •••• AB12');
      expect(relue.etat, EtatCle.verifiee);
      expect(relue.verifieeLe, isNotNull);
      expect(relue.verifieeLe!.millisecondsSinceEpoch, inInclusiveRange(avant, apres));
    },
  );

  test('US-21 CA-3 : une clé refusée n’est pas enregistrée, et l’ancienne reste en place', () async {
    await depot.enregistrer(cleClaude);
    service.reponse = ReponseService.refusee;
    await expectLater(
      depot.enregistrer(cleMistral),
      throwsA(
        isA<CleRefusee>().having((r) => r.toString(), 'message', startsWith('Mistral refuse cette clé. Vérifiez')),
      ),
    );
    expect((await depot.lire())!.derniers, 'AB12');
    expect(await cleVerifiee(), 1);
    await expectLater(depot.enregistrer('   '), throwsA(isA<CleVide>()));
  });

  test(
    'US-21 CA-4 : sans connexion, la clé est enregistrée non vérifiée ; « Vérifier » la vérifie plus tard',
    () async {
      service.reponse = ReponseService.injoignable;
      final enregistree = await depot.enregistrer(cleClaude);
      expect(enregistree.etat, EtatCle.nonVerifiee);
      expect(enregistree.verifieeLe, isNull);
      expect(await cleVerifiee(), 0);

      service.reponse = ReponseService.injoignable;
      expect((await depot.verifier()).etat, EtatCle.nonVerifiee, reason: 'toujours pas de connexion');
      service.reponse = ReponseService.acceptee;
      expect((await depot.verifier()).etat, EtatCle.verifiee);
      expect(await cleVerifiee(), 1);
      service.reponse = ReponseService.refusee;
      expect((await depot.verifier()).etat, EtatCle.refusee, reason: 'clé révoquée depuis');
      expect(await cleVerifiee(), 0);
      expect((await depot.lire())!.derniers, 'AB12', reason: 'la clé refusée reste, à remplacer');
    },
  );

  test('US-21 CA-5 : une nouvelle clé valide remplace l’ancienne, seule la nouvelle est conservée', () async {
    await depot.enregistrer(cleClaude);
    await depot.enregistrer(cleMistral);
    final relue = (await depot.lire())!;
    expect(relue.fournisseur, Fournisseur.mistral);
    expect(relue.derniers, 'CD34');
    expect(coffre.contenu.values.join(), isNot(contains(cleClaude)));
  });

  test('US-21 CA-1 : la version d’usage déclare l’accès à internet, sans quoi la vérification échouerait', () {
    final manifeste = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifeste, contains('android.permission.INTERNET'));
  });

  group('US-21 CA-1 : vérification par la liste des modèles du service (appel gratuit)', () {
    Future<ReponseService> verifier(Fournisseur f, http.Response Function(http.Request) reponse) =>
        VerificateurHttp(MockClient((r) async => reponse(r))).verifier('cle-essai', f);

    test('US-21 CA-1 : Claude, adresse et en-têtes attendus ; 200 = acceptée, 401 = refusée', () async {
      late http.Request demande;
      expect(
        await verifier(Fournisseur.claude, (r) => (demande = r, http.Response('{}', 200)).$2),
        ReponseService.acceptee,
      );
      expect(demande.method, 'GET');
      expect(demande.url.toString(), 'https://api.anthropic.com/v1/models');
      expect(demande.headers['x-api-key'], 'cle-essai');
      expect(demande.headers['anthropic-version'], isNotNull);
      expect(await verifier(Fournisseur.claude, (_) => http.Response('{}', 401)), ReponseService.refusee);
      expect(await verifier(Fournisseur.claude, (_) => http.Response('{}', 403)), ReponseService.refusee);
    });

    test('US-21 CA-1 : Mistral, adresse et jeton attendus ; 401 = refusée', () async {
      late http.Request demande;
      expect(
        await verifier(Fournisseur.mistral, (r) => (demande = r, http.Response('{}', 200)).$2),
        ReponseService.acceptee,
      );
      expect(demande.url.toString(), 'https://api.mistral.ai/v1/models');
      expect(demande.headers['authorization'], 'Bearer cle-essai');
      expect(await verifier(Fournisseur.mistral, (_) => http.Response('{}', 401)), ReponseService.refusee);
    });

    test('US-21 CA-4 : pas de connexion ou service en panne = injoignable', () async {
      expect(
        await verifier(Fournisseur.claude, (_) => throw const SocketException('pas de réseau')),
        ReponseService.injoignable,
      );
      expect(
        await verifier(Fournisseur.claude, (_) => throw http.ClientException('coupé')),
        ReponseService.injoignable,
      );
      expect(await verifier(Fournisseur.claude, (_) => throw TimeoutException('lent')), ReponseService.injoignable);
      expect(await verifier(Fournisseur.claude, (_) => http.Response('{}', 529)), ReponseService.injoignable);
    });
  });
}

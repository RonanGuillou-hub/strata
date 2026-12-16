import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:material_ui/material_ui.dart';

import 'package:sqflite/sqflite.dart';

import 'donnees/cle_acces.dart';
import 'donnees/depot_cours.dart';
import 'donnees/depot_modules.dart';
import 'donnees/depot_parametres.dart';
import 'donnees/depot_seances.dart';
import 'donnees/mise_a_jour.dart';
import 'donnees/rappel.dart';
import 'donnees/sauvegarde.dart';
import 'donnees/service_ia.dart';
import 'donnees/plantages.dart' show ObservateurEcrans;
import 'donnees/signalement.dart';
import 'configuration.dart' show adresseRetour, couleursDeTest;
import 'ecrans/accueil.dart';
import 'ecrans/selecteur_fichier.dart' show ChoisirFichier, PartagerCours;
import 'ecrans/alerte_version.dart';
import 'ecrans/carte_du_jour.dart' show dateLongue;
import 'ecrans/image_rappel.dart';
import 'ecrans/lancement.dart';
import 'ecrans/notification.dart';
import 'ecrans/version_de_test.dart';
import 'theme/theme_strata.dart';

/// L'application Strata : thème du design system, interface en français (ENF-06).
/// Les écrans reçoivent l'accès aux données (dépôts) par leurs paramètres, tirés de la base ouverte au démarrage.
/// Une restauration (US-34 CA-4) remplace la base : l'application revient alors à l'accueil, reconstruit.
class StrataApp extends StatefulWidget {
  /// Application dont la base est déjà ouverte : elle s'ouvre sur l'accueil (tests d'écran).
  const StrataApp({
    super.key,
    required Database this.base,
    this.coffre = const CoffreAndroid(),
    this.verificateur,
    this.serviceIa,
    this.notifieur,
    this.observateurs = const [],
    this.signalement,
    this.miseAJour,
    this.partagerCours,
    this.choisirCours,
  }) : ouvrir = null;

  /// Application au lancement (main.dart) : l'écran de lancement ouvre la base, puis passe à l'accueil (T-10).
  const StrataApp.auLancement({
    super.key,
    required Future<Database> Function() this.ouvrir,
    this.coffre = const CoffreAndroid(),
    this.verificateur,
    this.serviceIa,
    this.notifieur,
    this.observateurs = const [],
    this.signalement,
    this.miseAJour,
    this.partagerCours,
    this.choisirCours,
  }) : base = null;

  final Database? base;

  /// Ouvre la base pendant l'écran de lancement.
  final Future<Database> Function()? ouvrir;

  /// Où ranger la clé d'accès : le coffre d'Android, ou un coffre en mémoire dans les tests.
  final Coffre coffre;

  /// Qui vérifie la clé : le service par internet, ou une doublure dans les tests.
  final VerificateurCle? verificateur;

  /// Qui génère les cartes : le service d'IA par internet, ou une doublure dans les tests (US-05).
  final ServiceIa? serviceIa;

  /// Les notifications d'Android du rappel du matin (US-35) ; sans elles (tests d'écran), pas de rappel.
  final Notifieur? notifieur;

  /// Qui suit les changements d'écran : l'écran ouvert, joint aux rapports de plantage (T-13 CA-1).
  final List<NavigatorObserver> observateurs;

  /// Le service de signalement (US-41) : celui des tests, sinon un service créé si une adresse est fixée à la
  /// construction (CA-5) ; sans adresse, pas de « Signaler ».
  final Signalement? signalement;

  /// Ce que Strata sait d'une version plus récente (US-44) : seulement dans la version signée ; sinon null (CA-7).
  final MiseAJour? miseAJour;

  /// Le partage d'Android et le sélecteur de fichiers du partage d'un cours (US-86) ; des doublures dans les tests.
  final PartagerCours? partagerCours;
  final ChoisirFichier? choisirCours;

  @override
  State<StrataApp> createState() => _EtatStrataApp();
}

class _EtatStrataApp extends State<StrataApp> {
  final _navigateur = GlobalKey<NavigatorState>();

  /// La base ouverte ; remplacée par une restauration (US-34).
  late Database? _base = widget.base;

  /// Change à chaque restauration : l'accueil repart de zéro, sur les nouvelles données.
  var _generation = 0;

  /// La zone capturée pour un signalement : tout ce qu'affiche l'application (US-41 CA-3).
  final _zoneCapture = GlobalKey();
  late final Signalement? _signalement =
      widget.signalement ?? (adresseRetour.isEmpty ? null : Signalement(adresse: adresseRetour, capturer: _capturer));

  /// L'image de l'écran affiché, en PNG, gardée en mémoire seulement.
  Future<Uint8List?> _capturer() async {
    final objet = _zoneCapture.currentContext?.findRenderObject();
    if (objet is! RenderRepaintBoundary) return null;
    final image = await objet.toImage(pixelRatio: 1.5);
    final octets = await image.toByteData(format: ImageByteFormat.png);
    return octets?.buffer.asUint8List();
  }

  @override
  void initState() {
    super.initState();
    // Toucher la notification du rappel, ou « Réviser » : l'accueil, sur la carte du jour (US-35 CA-4, CA-5).
    widget.notifieur?.initialiser(() => _navigateur.currentState?.popUntil((route) => route.isFirst));
  }

  /// Remplace la base par la sauvegarde (US-34 CA-4) : les écrans ouverts sont fermés, l'accueil reconstruit, et la
  /// notification le dit. Un refus ([SauvegardeRefusee]) laisse tout en place.
  Future<void> _remplacer(Uint8List octets, ContenuSauvegarde contenu) async {
    final nouvelle = await remplacerBase(_base!, octets);
    _navigateur.currentState?.popUntil((route) => route.isFirst);
    setState(() {
      _base = nouvelle;
      _generation++;
    });
    final date = contenu.date;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final contexte = _navigateur.currentContext;
      if (contexte == null) return;
      signaler(
        contexte,
        date == null ? 'Données restaurées' : 'Données restaurées : sauvegarde du ${dateLongue(date)}',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final base = _base;
    return MaterialApp(
      title: 'Strata',
      navigatorKey: _navigateur,
      navigatorObservers: [...widget.observateurs, if (_signalement case final s?) ObservateurEcrans(s)],
      builder: (context, enfant) {
        final ecran = switch (_signalement) {
          null => enfant!,
          final s => PorteSignalement(
            signalement: s,
            child: RepaintBoundary(key: _zoneCapture, child: enfant),
          ),
        };
        final porte = switch (widget.miseAJour) {
          null => ecran,
          final m => PorteMiseAJour(miseAJour: m, child: ecran),
        };
        return couleursDeTest ? BandeTest(child: porte) : porte;
      },
      debugShowCheckedModeBanner: false,
      theme: themeStrata(),
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: base != null
          ? _accueil(base)
          : EcranLancement(
              ouvrir: widget.ouvrir!,
              suite: (ouverte) {
                _base = ouverte;
                return _accueil(ouverte);
              },
            ),
    );
  }

  Widget _accueil(Database base) => EcranAccueil(
    key: ValueKey('accueil-$_generation'),
    depotCours: DepotCours(base),
    depotModules: DepotModules(base),
    depotSeances: DepotSeances(base),
    depotParametres: DepotParametres(base),
    depotCle: DepotCle(coffre: widget.coffre, base: base, verificateur: widget.verificateur ?? VerificateurHttp()),
    serviceIa: widget.serviceIa,
    melange: Random(),
    remplacerBase: _remplacer,
    partagerCours: widget.partagerCours,
    choisirCours: widget.choisirCours,
    rappels: widget.notifieur == null
        ? null
        : Rappels(DepotRappel(base), widget.notifieur!, dessiner: dessinerCarteDuJour),
  );
}

// US-82 : ajouter un cours en photos (maquette du 17 décembre 2026, entrée de la variante A, grille de photos). On
// prend les pages avec l'appareil photo ou on les choisit dans la galerie ; elles s'affichent en grille, dans l'ordre
// des pages ; un appui ouvre « Avancer / Reculer / Retirer », un appui long déplace la photo. « Transcrire » envoie
// chaque photo au service d'IA ; les pages transcrites forment une ressource « Photos » du module.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../donnees/cle_acces.dart';
import '../donnees/depot_ressources.dart';
import '../donnees/lecture_ressources.dart';
import '../donnees/service_ia.dart';
import '../regles/transcription.dart';
import '../theme/couleurs_strata.dart';
import 'composants_fiche.dart';
import 'titre_barre.dart';
import 'volet.dart';

/// Prend une photo avec l'appareil, ou en choisit plusieurs dans la galerie ; vide si l'on renonce.
typedef PrendrePhotos = Future<List<Uint8List>> Function({required bool appareil});

/// L'empreinte d'une photo, pour repérer une page en double ; null si elle ne se lit pas.
typedef EmpreinteDe = Future<List<bool>?> Function(Uint8List jpeg);

/// Appareil photo et galerie d'Android ; la photo est réduite à 1 568 pixels de côté avant d'être lue (CA-4).
Future<List<Uint8List>> prendreAvecAndroid({required bool appareil}) async {
  final selecteur = ImagePicker();
  final fichiers = appareil
      ? [
          ?await selecteur.pickImage(
            source: ImageSource.camera,
            maxWidth: coteMaxPhoto,
            maxHeight: coteMaxPhoto,
            imageQuality: 85,
            requestFullMetadata: false,
          ),
        ]
      : await selecteur.pickMultiImage(
          maxWidth: coteMaxPhoto,
          maxHeight: coteMaxPhoto,
          imageQuality: 85,
          requestFullMetadata: false,
        );
  return [for (final f in fichiers) await f.readAsBytes()];
}

/// L'empreinte par le décodeur de Flutter : la photo réduite à 17 × 16 points, en gris.
Future<List<bool>?> empreinteAvecFlutter(Uint8List jpeg) async {
  try {
    final codec = await ui.instantiateImageCodec(jpeg, targetWidth: largeurEmpreinte, targetHeight: hauteurEmpreinte);
    final image = (await codec.getNextFrame()).image;
    final rgba = await image.toByteData();
    image.dispose();
    if (rgba == null) return null;
    final points = rgba.buffer.asUint8List();
    return empreinte([
      for (var i = 0; i < points.length; i += 4)
        (0.299 * points[i] + 0.587 * points[i + 1] + 0.114 * points[i + 2]).round(),
    ]);
  } on Exception {
    return null;
  }
}

class _Photo {
  _Photo(this.octets);
  final Uint8List octets;
  List<bool>? empreinte;
}

/// Ce que rend l'écran : la ressource créée, et le message de la fiche du module.
typedef PhotosTranscrites = ({Ressource ressource, String message});

class EcranPhotos extends StatefulWidget {
  const EcranPhotos({
    super.key,
    required this.moduleId,
    required this.nomModule,
    required this.depotRessources,
    required this.transcripteur,
    this.prendre = prendreAvecAndroid,
    this.empreinteDe = empreinteAvecFlutter,
    this.parametres,
  });

  final int moduleId;
  final String nomModule;
  final DepotRessources depotRessources;
  final Transcripteur transcripteur;
  final PrendrePhotos prendre;
  final EmpreinteDe empreinteDe;

  /// Ouvre les Paramètres, pour la clé d'accès (CA-6).
  final Future<void> Function()? parametres;

  @override
  State<EcranPhotos> createState() => _EtatPhotos();
}

class _EtatPhotos extends State<EcranPhotos> {
  final _photos = <_Photo>[];
  Fournisseur? _fournisseur;
  var _cleLue = false;

  /// Ce qu'il faut savoir du modèle choisi (CA-3).
  String? _avertissement;

  /// La transcription en cours ; null avant.
  List<EtatPage>? _etats;
  Annulation? _annulation;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final fournisseur = await widget.transcripteur.fournisseur();
    final modele = fournisseur == null ? null : await widget.transcripteur.modele(widget.moduleId, fournisseur);
    if (!mounted) return;
    setState(() {
      _fournisseur = fournisseur;
      _cleLue = true;
      _avertissement = modele == null ? null : avertissementModele(modele);
    });
  }

  bool get _cleOk => _fournisseur != null;
  List<int?> get _doubles => photosEnDouble([for (final p in _photos) p.empreinte]);

  Future<void> _prendre({required bool appareil}) async {
    final nouvelles = await widget.prendre(appareil: appareil);
    if (nouvelles.isEmpty || !mounted) return;
    final photos = [for (final o in nouvelles) _Photo(o)];
    setState(() => _photos.addAll(photos));
    for (final p in photos) {
      p.empreinte = await widget.empreinteDe(p.octets);
    }
    if (mounted) setState(() {});
  }

  void _deplacer(int de, int vers) {
    if (de == vers || vers < 0 || vers >= _photos.length) return;
    setState(() => _photos.insert(vers, _photos.removeAt(de)));
  }

  /// Un appui sur une photo : avancer, reculer ou la retirer (choix du 17/12/2026, rien n'est caché).
  Future<void> _voletPhoto(int i) async {
    final action = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      backgroundColor: CouleursStrata.fond,
      builder: (contexte) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TeteVolet('Page ${i + 1}'),
              ChoixVolet(
                icone: Icons.arrow_back,
                libelle: 'Avancer',
                explication: i == 0 ? 'C’est déjà la première page.' : 'Elle devient la page $i.',
                choisir: i == 0 ? null : () => Navigator.pop(contexte, -1),
              ),
              ChoixVolet(
                icone: Icons.arrow_forward,
                libelle: 'Reculer',
                explication: i == _photos.length - 1
                    ? 'C’est déjà la dernière page.'
                    : 'Elle devient la page ${i + 2}.',
                choisir: i == _photos.length - 1 ? null : () => Navigator.pop(contexte, 1),
              ),
              ChoixVolet(
                icone: Icons.delete_outline,
                libelle: 'Retirer',
                explication: 'La photo est retirée du cours.',
                choisir: () => Navigator.pop(contexte, 0),
              ),
            ],
          ),
        ),
      ),
    );
    if (action == null || !mounted) return;
    if (action == 0) {
      setState(() => _photos.removeAt(i));
    } else {
      _deplacer(i, i + action);
    }
  }

  Future<void> _voletAjout() async {
    final appareil = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      backgroundColor: CouleursStrata.fond,
      builder: (contexte) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const TeteVolet('Ajouter des pages'),
              ChoixVolet(
                icone: Icons.photo_camera_outlined,
                libelle: 'Appareil photo',
                explication: 'Une page à la fois.',
                choisir: () => Navigator.pop(contexte, true),
              ),
              ChoixVolet(
                icone: Icons.photo_library_outlined,
                libelle: 'Galerie',
                explication: 'Plusieurs pages d’un coup.',
                choisir: () => Navigator.pop(contexte, false),
              ),
            ],
          ),
        ),
      ),
    );
    if (appareil != null) await _prendre(appareil: appareil);
  }

  Future<void> _transcrire() async {
    final pages = [for (final p in _photos) p.octets];
    final annulation = _annulation = Annulation();
    setState(() {
      _etats = List.filled(pages.length, EtatPage.attente);
      _erreur = null;
    });
    List<String?> textes;
    try {
      textes = await widget.transcripteur.transcrire(
        pages,
        moduleId: widget.moduleId,
        annulation: annulation,
        suivi: (i, e) {
          if (mounted) setState(() => _etats![i] = e);
        },
      );
    } on TranscriptionSansCle {
      _finEnErreur('Il manque la clé d’accès pour transcrire.');
      return;
    } on ErreurServiceIa catch (e) {
      _finEnErreur(e.message);
      return;
    }
    final faites = textes.nonNulls.where((t) => t.isNotEmpty).toList();
    if (faites.isEmpty) {
      _finEnErreur('Aucune page n’a pu être transcrite. Réessayez plus tard.');
      return;
    }
    final existantes = {for (final r in await widget.depotRessources.lister(widget.moduleId)) r.titre.toLowerCase()};
    final titre = titreDeTranscription(faites.first);
    final nom = nomDisponible(titre.isEmpty ? 'Photos' : titre, (n) => existantes.contains(n.toLowerCase()));
    final Ressource ressource;
    try {
      ressource = await widget.depotRessources.ajouter(widget.moduleId, ressourceDesPages(faites, nom: nom));
    } on RessourceRefusee catch (refus) {
      _finEnErreur(refus.message);
      return;
    }
    if (!mounted) return;
    final echecs = [
      for (var i = 0; i < textes.length; i++)
        if (textes[i] == null && _etats![i] == EtatPage.echec) i + 1,
    ];
    final n = faites.length;
    final sections = ressource.nbSections == 1 ? '1 section' : '${ressource.nbSections} sections';
    final message = StringBuffer('${n == 1 ? '1 page transcrite' : '$n pages transcrites'}, $sections.');
    if (echecs.isNotEmpty) message.write(' Non transcrite : page ${echecs.join(', ')}.');
    Navigator.of(context).pop<PhotosTranscrites>((ressource: ressource, message: message.toString()));
  }

  void _finEnErreur(String message) {
    if (!mounted) return;
    setState(() {
      _etats = null;
      _erreur = message;
    });
  }

  /// Quitter : des photos choisies se perdent, une transcription en cours s'arrête (pages faites gardées).
  Future<void> _quitter() async {
    if (_etats != null) {
      _annulation?.annuler();
      return;
    }
    if (_photos.isEmpty ||
        await demanderAbandon(
          context,
          'Les photos choisies ne seront pas gardées.',
          titre: 'Abandonner les photos ?',
        )) {
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final enCours = _etats != null;
    return PopScope(
      canPop: _photos.isEmpty && !enCours,
      onPopInvokedWithResult: (sorti, _) {
        if (!sorti) _quitter();
      },
      child: Scaffold(
        backgroundColor: CouleursStrata.grisClair,
        appBar: AppBar(
          leading: IconButton(tooltip: 'Fermer', icon: const Icon(Icons.close), onPressed: _quitter),
          title: TitreBarre(
            enCours ? 'Transcription' : 'Photos à transcrire',
            sousTitre: _photos.isEmpty ? widget.nomModule : '${widget.nomModule} · ${_pages(_photos.length)}',
          ),
        ),
        body: enCours ? _progression() : (_photos.isEmpty ? _vide() : _grille()),
        bottomNavigationBar: enCours ? _barreArret() : (_photos.isEmpty ? _barreVide() : _barreTranscrire()),
      ),
    );
  }

  Widget _notes() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (_erreur case final e?) _Note(icone: Icons.error_outline, texte: e, erreur: true),
      if (_cleLue && !_cleOk)
        _Note(
          icone: Icons.key_off_outlined,
          texte: 'Il manque la clé d’accès pour transcrire les photos.',
          erreur: true,
          action: widget.parametres == null
              ? null
              : OutlinedButton.icon(
                  onPressed: () async {
                    await widget.parametres!();
                    await _charger();
                  },
                  icon: const Icon(Icons.key_outlined),
                  label: const Text('Clé'),
                ),
        ),
      if (_avertissement case final a?) _Note(icone: Icons.info_outline, texte: a),
      if (_doubles.indexed.where((d) => d.$2 != null).firstOrNull case (final i, final j?))
        _Note(
          icone: Icons.content_copy_outlined,
          texte: 'Les pages ${j + 1} et ${i + 1} sont la même photo. Retirez-en une.',
        ),
    ],
  );

  Widget _vide() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      _notes(),
      CadreFiche(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
          child: Column(
            children: [
              Icon(Icons.crop_free, size: 96, color: CouleursStrata.marine),
              const SizedBox(height: 12),
              Text(
                'Cadrez toute la page, bien à plat.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(color: CouleursStrata.marine),
              ),
              const SizedBox(height: 8),
              Text(
                'Une page par photo, dans l’ordre du cours. Le texte est lu par le service d’IA ; '
                'les photos ne sont pas gardées.',
                textAlign: TextAlign.center,
                style: TextStyle(color: CouleursStrata.texteSecondaire),
              ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _grille() {
    final doubles = _doubles;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
      children: [
        _notes(),
        CadreFiche(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: GridView.count(
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 3 / 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final (i, p) in _photos.indexed)
                  _Vignette(
                    key: ObjectKey(p),
                    rang: i,
                    nombre: _photos.length,
                    photo: p.octets,
                    enDouble: doubles[i] != null,
                    appui: () => _voletPhoto(i),
                    retirer: () => setState(() => _photos.removeAt(i)),
                    deplacer: _deplacer,
                  ),
                _CaseAjout(appui: _voletAjout),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _barreVide() => _Barre(
    children: [
      Expanded(
        child: OutlinedButton.icon(
          onPressed: () => _prendre(appareil: false),
          icon: const Icon(Icons.photo_library_outlined),
          label: const Text('Galerie'),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: FilledButton.icon(
          onPressed: () => _prendre(appareil: true),
          icon: const Icon(Icons.photo_camera_outlined),
          label: const Text('Appareil photo'),
        ),
      ),
    ],
  );

  Widget _barreTranscrire() => _Barre(
    children: [
      Expanded(
        child: FilledButton.icon(
          onPressed: _cleOk ? _transcrire : null,
          icon: const Icon(Icons.document_scanner_outlined),
          label: Text('Transcrire ${_pages(_photos.length)}'),
        ),
      ),
    ],
  );

  Widget _progression() {
    final etats = _etats!;
    final faites = etats.where((e) => e == EtatPage.faite || e == EtatPage.echec).length;
    final courante = etats.indexWhere((e) => e == EtatPage.enCours || e == EtatPage.nouvelEssai);
    final textes = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        CadreFiche(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          'Page ${(courante < 0 ? faites : courante) + 1} sur ${etats.length}',
                          style: textes.titleMedium?.copyWith(
                            color: CouleursStrata.marine,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                LinearProgressIndicator(value: faites / etats.length, minHeight: 8),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        CadreFiche(
          child: Column(
            children: [
              for (final (i, e) in etats.indexed) ...[
                if (i > 0) Divider(height: 1, color: CouleursStrata.filetLeger),
                _LignePage(rang: i, etat: e),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _barreArret() => _Barre(
    children: [
      Expanded(
        child: OutlinedButton.icon(
          onPressed: () => _annulation?.annuler(),
          icon: const Icon(Icons.stop_circle_outlined),
          label: const Text('Arrêter'),
        ),
      ),
    ],
  );
}

String _pages(int n) => n == 1 ? '1 page' : '$n pages';

class _Barre extends StatelessWidget {
  const _Barre({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => BarreUneAction(bouton: Row(children: children));
}

class _Note extends StatelessWidget {
  const _Note({required this.icone, required this.texte, this.erreur = false, this.action});
  final IconData icone;
  final String texte;
  final bool erreur;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: erreur ? CouleursStrata.dangerClair : CouleursStrata.etatAmbre,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icone, color: erreur ? CouleursStrata.danger : CouleursStrata.marine),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(texte),
              if (action case final a?) ...[const SizedBox(height: 8), a],
            ],
          ),
        ),
      ],
    ),
  );
}

/// Une photo de la grille : son numéro de page, sa croix « Retirer », l'ambre d'un double (CA-2) ; un appui long la
/// soulève pour la déplacer ; lue « Page 3 sur 10 », avec les actions « Avancer » et « Reculer » (CA-8).
class _Vignette extends StatelessWidget {
  const _Vignette({
    super.key,
    required this.rang,
    required this.nombre,
    required this.photo,
    required this.enDouble,
    required this.appui,
    required this.retirer,
    required this.deplacer,
  });
  final int rang;
  final int nombre;
  final Uint8List photo;
  final bool enDouble;
  final VoidCallback appui;
  final VoidCallback retirer;
  final void Function(int de, int vers) deplacer;

  Widget _image({double opacite = 1}) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: Opacity(
      opacity: opacite,
      child: Image.memory(photo, fit: BoxFit.cover, cacheWidth: 300, gaplessPlayback: true),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final ambre = CouleursStrata.ambre;
    final contenu = Stack(
      fit: StackFit.expand,
      children: [
        _image(),
        if (enDouble)
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: ambre, width: 3),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        Positioned(
          left: 6,
          top: 6,
          child: Container(
            constraints: const BoxConstraints(minWidth: 26),
            height: 26,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: CouleursStrata.marineCharte, borderRadius: BorderRadius.circular(13)),
            child: Text(
              '${rang + 1}',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
            ),
          ),
        ),
        Positioned(
          right: -4,
          top: -4,
          child: IconButton(
            tooltip: 'Retirer la page ${rang + 1}',
            onPressed: retirer,
            icon: Container(
              width: 26,
              height: 26,
              decoration: const BoxDecoration(color: Color(0xEBFFFFFF), shape: BoxShape.circle),
              child: Icon(Icons.close, size: 18, color: CouleursStrata.marineCharte),
            ),
          ),
        ),
        if (enDouble)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ambre,
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
              ),
              child: Text(
                'En double',
                style: TextStyle(color: CouleursStrata.surAmbre, fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
          ),
      ],
    );
    return DragTarget<int>(
      onWillAcceptWithDetails: (d) => d.data != rang,
      onAcceptWithDetails: (d) => deplacer(d.data, rang),
      builder: (context, candidats, _) => Semantics(
        label: 'Page ${rang + 1} sur $nombre${enDouble ? ', en double' : ''}',
        button: true,
        excludeSemantics: true,
        onTap: appui,
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'Retirer'): retirer,
          if (rang > 0) const CustomSemanticsAction(label: 'Avancer'): () => deplacer(rang, rang - 1),
          if (rang < nombre - 1) const CustomSemanticsAction(label: 'Reculer'): () => deplacer(rang, rang + 1),
        },
        child: LongPressDraggable<int>(
          data: rang,
          feedback: SizedBox(
            width: 110,
            height: 146,
            child: Transform.rotate(
              angle: -0.035,
              child: Material(elevation: 8, borderRadius: BorderRadius.circular(8), child: _image()),
            ),
          ),
          childWhenDragging: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: CouleursStrata.grisMoyen, width: 2),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: GestureDetector(
            onTap: appui,
            child: AnimatedScale(
              scale: candidats.isEmpty ? 1 : 0.92,
              duration: const Duration(milliseconds: 120),
              child: contenu,
            ),
          ),
        ),
      ),
    );
  }
}

class _CaseAjout extends StatelessWidget {
  const _CaseAjout({required this.appui});
  final VoidCallback appui;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Ajouter des pages',
    excludeSemantics: true,
    child: InkWell(
      key: const ValueKey('ajouter-photos'),
      onTap: appui,
      borderRadius: BorderRadius.circular(8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: CouleursStrata.marine, width: 1.5),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_a_photo_outlined, color: CouleursStrata.marine),
            const SizedBox(height: 6),
            Text(
              'Ajouter',
              style: TextStyle(fontWeight: FontWeight.w700, color: CouleursStrata.marine),
            ),
          ],
        ),
      ),
    ),
  );
}

class _LignePage extends StatelessWidget {
  const _LignePage({required this.rang, required this.etat});
  final int rang;
  final EtatPage etat;

  @override
  Widget build(BuildContext context) {
    final (icone, couleur, detail) = switch (etat) {
      EtatPage.attente => (Icons.schedule, CouleursStrata.gris, 'en attente'),
      EtatPage.enCours => (null, CouleursStrata.marine, 'en cours'),
      EtatPage.faite => (Icons.check_circle, CouleursStrata.vertFonce, 'transcrite'),
      EtatPage.nouvelEssai => (Icons.error_outline, CouleursStrata.danger, 'nouvel essai dans 10 s'),
      EtatPage.echec => (Icons.error, CouleursStrata.danger, 'non transcrite'),
    };
    return Semantics(
      label: 'Page ${rang + 1}, $detail',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            // La page en cours tourne, comme l'étape en cours de la génération des cartes (demande du 17/12/2026).
            if (etat == EtatPage.enCours)
              const SizedBox(
                key: ValueKey('page-en-cours'),
                width: 22,
                height: 22,
                child: Padding(padding: EdgeInsets.all(2), child: CircularProgressIndicator(strokeWidth: 2.5)),
              )
            else
              Icon(icone, color: couleur, size: 22),
            const SizedBox(width: 12),
            Text('Page ${rang + 1}'),
            const Spacer(),
            Text(detail, style: TextStyle(fontSize: 13, color: CouleursStrata.texteSecondaire)),
          ],
        ),
      ),
    );
  }
}

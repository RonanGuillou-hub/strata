// US-82 : un cours imprimé, pris en photos. Chaque photo part au service d'IA en un appel, réduite à 1 568 pixels de
// côté, et revient en Markdown ; les pages forment une ressource « Photos », découpée d'après ses titres comme un
// fichier Markdown. Strata garde le texte, pas les photos.
//
// Coût (essai du 14/12/2026, 10 photos d'un guide imprimé, effort bas) : environ 1 800 jetons lus et 1 050 écrits
// par page ; Sonnet 5.5 0,014 $ et 5 s par page, fidèle ; Haiku 5.5 0,001 $, mais il complète le texte coupé et
// invente un titre. Une seule fois par cours : rien n'est régénéré.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';

import '../donnees/cle_acces.dart';
import '../donnees/depot_cours.dart';
import '../donnees/depot_parametres.dart';
import '../donnees/lecture_ressources.dart';
import '../donnees/modeles_ia.dart';
import '../donnees/service_ia.dart';

/// La consigne de la transcription (essai du 14/12/2026).
const consigneTranscription = '''
Tu transcris la photo d'une page de cours en Markdown, fidèlement, sans rien ajouter ni résumer.
- Transcris toute la page, du haut en bas : chaque ligne, chaque entrée d'une liste, chaque mot, même si la liste est longue ou répétitive. Ne t'arrête pas aux premières entrées.
- Un texte en plusieurs colonnes côte à côte : lis chaque ligne de gauche à droite, jusqu'à la dernière colonne, et écris-le en tableau Markdown avec autant de colonnes.
- Recopie les titres et les mots tels quels : n'invente ni titre, ni traduction, ni exemple, et garde l'orthographe de la page.
- Titres : # pour un titre de chapitre (« 5. La méthode… »), ## pour un sous-titre (« Bloc 3 – … », « Étape 2 – … »).
- Listes à puces en « - » ; tableaux en tableaux Markdown ; formules en LaTeX entre \$ ; gras gardé en **…**.
- N'écris ni l'en-tête ni le pied de page qui se répètent (titre du document, « Page 7 »), ni le texte d'une autre feuille visible en bord de photo.
- Un mot illisible : [illisible]. Un texte coupé par le bord de la photo : écris ce qui se lit, suivi de […].
- Un schéma ou une image sans texte : [figure : une ligne qui la décrit].
Avant de répondre, vérifie que chaque ligne et chaque colonne de la page est dans ton texte. Rends seulement le Markdown.''';

const messageTranscription = 'Transcris cette page.';

/// Ce qu'on dit du modèle avant de transcrire, sans rien bloquer (US-82 CA-3) : chez Mistral, Medium a oublié un tiers
/// d'une fiche en trois colonnes, Large rien (essai du 19/12/2026) ; Small, moins fort, n'est pas essayé. Null sinon.
String? avertissementModele(String modele) =>
    modele.startsWith('mistral-') && modele != modelesProposes[Fournisseur.mistral]!.first.id
    ? '${nomModele(modele)} peut oublier des mots, surtout sur une page en colonnes. Large est plus fidèle.'
    : null;

/// Le plus grand côté d'une photo envoyée : au-delà, le service la réduit lui-même et facture autant.
const coteMaxPhoto = 1568.0;

/// Plafond de jetons écrits par page, réflexion comprise (essai : 1 050 en moyenne, 2 100 au plus).
const maxJetonsTranscription = 8000;

/// Effort de la transcription : bas suffit pour une page imprimée (essais des 14 et 17/12/2026).
const effortTranscription = 'low';

/// Le premier titre d'une transcription, sans ses marques Markdown : le nom de la ressource (choix du 17/12/2026,
/// une photo n'a pas de nom de fichier) ; vide s'il n'y en a pas.
String titreDeTranscription(String markdown) {
  for (final ligne in const LineSplitter().convert(markdown)) {
    final m = RegExp(r'^\s{0,3}#{1,6}\s+(.+?)\s*#*\s*$').firstMatch(ligne);
    if (m != null) {
      final titre = m.group(1)!.replaceAll(RegExp(r'[*_`]'), '').trim();
      if (titre.isNotEmpty) return titre;
    }
  }
  return '';
}

/// [nom], ou « nom (2) », « nom (3) »… s'il est déjà [pris] dans le module (RG-52).
String nomDisponible(String nom, bool Function(String) pris) {
  if (!pris(nom)) return nom;
  for (var i = 2; ; i++) {
    final autre = '$nom ($i)';
    if (!pris(autre)) return autre;
  }
}

/// Les pages transcrites, dans l'ordre, en une ressource « Photos » nommée [nom], découpée d'après ses titres comme un
/// fichier Markdown (CA-5). Lève [FichierVide] si aucune page n'a de texte.
RessourceLue ressourceDesPages(List<String> pages, {required String nom}) {
  final texte = pages.map((p) => p.trim()).where((p) => p.isNotEmpty).join('\n\n');
  final lue = lireRessource(codeType: 'markdown', nomFichier: '$nom.md', octets: utf8.encode(texte));
  return RessourceLue(
    codeType: 'photos',
    nomFichier: nom,
    contenu: lue.contenu,
    sections: [
      for (final s in lue.sections)
        SectionLue(rang: s.rang, niveau: s.niveau, titre: s.niveau == 0 ? nom : s.titre, contenu: s.contenu),
    ],
  );
}

// ------------------------------------------------------------------------------------------------- Photos en double

/// Taille de l'image réduite dont on tire l'empreinte d'une photo : 17 × 16 points gris, 256 comparaisons.
const largeurEmpreinte = 17, hauteurEmpreinte = 16;

/// Au plus tant de différences entre deux empreintes : la même page photographiée deux fois. Essai du 14/12/2026 :
/// 10 entre les deux photos de la même page, 35 au moins entre deux pages différentes.
const seuilDouble = 20;

/// L'empreinte d'une photo (« dHash ») : pour chaque point de l'image réduite en gris, est-il plus clair que son
/// voisin de droite ? Elle résiste à un léger décalage, à la lumière et à la compression.
List<bool> empreinte(List<int> gris) {
  assert(gris.length == largeurEmpreinte * hauteurEmpreinte);
  return [
    for (var y = 0; y < hauteurEmpreinte; y++)
      for (var x = 0; x < largeurEmpreinte - 1; x++)
        gris[y * largeurEmpreinte + x] > gris[y * largeurEmpreinte + x + 1],
  ];
}

int ecartEmpreintes(List<bool> a, List<bool> b) {
  var n = 0;
  for (var i = 0; i < a.length && i < b.length; i++) {
    if (a[i] != b[i]) n++;
  }
  return n;
}

/// Pour chaque photo, le rang (à partir de 0) d'une photo précédente de la même page, ou null (CA-2). Une empreinte
/// absente (photo illisible) n'est jamais un double.
List<int?> photosEnDouble(List<List<bool>?> empreintes) => [
  for (var i = 0; i < empreintes.length; i++)
    if (empreintes[i] case final e?)
      [
        for (var j = 0; j < i; j++)
          if (empreintes[j] case final f? when ecartEmpreintes(e, f) <= seuilDouble) j,
      ].firstOrNull
    else
      null,
];

// ------------------------------------------------------------------------------------------------- Transcription

/// Où en est une page (CA-4, CA-6).
enum EtatPage { attente, enCours, faite, nouvelEssai, echec }

/// Délai avant de relancer une page en échec (CA-6).
const delaiNouvelEssai = Duration(seconds: 10);

/// Transcrit les photos, une à une, avec le service et la clé de la génération.
class Transcripteur {
  Transcripteur({
    required this._base,
    required this._service,
    required this._depotCle,
    Future<void> Function(Duration)? attendre,
  }) : _attendre = attendre ?? Future<void>.delayed;

  final Database _base;
  final ServiceIa _service;
  final DepotCle _depotCle;
  final Future<void> Function(Duration) _attendre;

  /// Le modèle de la transcription : celui du cours du module, sinon celui de Paramètres, comme la génération (choix
  /// de l'utilisateur du 17/12/2026 : pas de réglage à part pour les photos ; « Équilibré » au départ).
  Future<String> modele(int moduleId, Fournisseur fournisseur) async {
    final gamme = (await coursPourModule(_base, moduleId)).modele;
    return gamme == null
        ? await DepotParametres(_base).modele(fournisseur)
        : modelesProposes[fournisseur]![gamme.index].id;
  }

  /// Le fournisseur de la clé enregistrée ; null sans clé. La transcription se fait avec le sien, Claude ou Mistral,
  /// comme la génération (CA-3, décision de l'utilisateur du 19/12/2026).
  Future<Fournisseur?> fournisseur() async => (await _depotCle.pourAppeler())?.fournisseur;

  /// Transcrit [pages] dans l'ordre, avec le modèle du cours du module [moduleId], et rend le texte de chacune (null :
  /// en échec, ou pas faite parce qu'arrêtée). [suivi] dit l'état de chaque page à mesure. Une page en échec est
  /// relancée une fois après [delaiNouvelEssai], puis laissée. « Arrêter » ([annulation]) garde les pages faites
  /// (CA-4). Chaque appel compte dans « Coût ce mois-ci » par le service (US-78). Sans clé d'accès :
  /// [TranscriptionSansCle] ; clé refusée : [CleRefuseeParLeService].
  Future<List<String?>> transcrire(
    List<Uint8List> pages, {
    required int moduleId,
    Annulation? annulation,
    void Function(int page, EtatPage etat)? suivi,
  }) async {
    final cle = await _depotCle.pourAppeler();
    if (cle == null) throw const TranscriptionSansCle();
    final modele = await this.modele(moduleId, cle.fournisseur);
    final textes = List<String?>.filled(pages.length, null);
    for (var i = 0; i < pages.length; i++) {
      for (var essai = 1; ; essai++) {
        if (annulation?.annulee ?? false) return textes;
        suivi?.call(i, EtatPage.enCours);
        try {
          final reponse = await _service.generer(
            cle: cle.cle,
            fournisseur: cle.fournisseur,
            consigne: consigneTranscription,
            message: messageTranscription,
            schema: null,
            image: pages[i],
            annulation: annulation,
            modele: modele,
            effort: effortTranscription,
            maxJetons: maxJetonsTranscription,
          );
          textes[i] = reponse.texte.trim();
          suivi?.call(i, EtatPage.faite);
          break;
        } on GenerationArretee {
          suivi?.call(i, EtatPage.attente);
          return textes;
        } on CleRefuseeParLeService {
          rethrow;
        } on ErreurServiceIa {
          if (essai >= 2) {
            suivi?.call(i, EtatPage.echec);
            break;
          }
          suivi?.call(i, EtatPage.nouvelEssai);
          await _attendre(delaiNouvelEssai);
        }
      }
    }
    return textes;
  }
}

/// Pas de clé d'accès : la transcription ne se lance pas (CA-6).
class TranscriptionSansCle implements Exception {
  const TranscriptionSansCle();
}

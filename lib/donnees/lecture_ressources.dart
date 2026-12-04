// Lire et découper une ressource au moment de l'ajout (US-03, DT-06) : PDF contenant du texte, ou notebook.
// Règles de découpage éprouvées par le spike T-07 (docs/spikes/T-07-pdf.md).

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:syncfusion_flutter_pdf/pdf.dart';

/// Une section de ressource : ce dont une carte est tirée (RG-07).
class SectionLue {
  const SectionLue({required this.rang, required this.niveau, required this.titre, required this.contenu});

  /// Place de la section dans la ressource, à partir de 1.
  final int rang;

  /// Niveau du titre : 1 pour le plus grand ; 0 pour le texte sans titre, qui porte le nom du fichier.
  final int niveau;
  final String titre;
  final String contenu;
}

/// Une ressource lue : son texte entier et ses sections.
class RessourceLue {
  const RessourceLue({required this.codeType, required this.nomFichier, required this.contenu, required this.sections});

  final String codeType;
  final String nomFichier;
  final String contenu;
  final List<SectionLue> sections;
}

/// Ajout refusé, avec l'explication montrée à l'auteur dans la liste des ressources (US-03 CA-13).
sealed class RessourceRefusee implements Exception {
  const RessourceRefusee(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Format non accepté (US-03 CA-6).
class FormatNonAccepte extends RessourceRefusee {
  const FormatNonAccepte()
    : super('Refusé : format non accepté. Formats acceptés : PDF, notebook (.ipynb) ou Markdown (.md).');
}

/// PDF scanné ou imprimé sous forme d'image (US-03 CA-7).
class SansTexteExploitable extends RessourceRefusee {
  const SansTexteExploitable()
    : super(
        'Refusé : ce PDF ne contient pas de texte lisible (sans doute scanné). '
        'Ajoutez plutôt le notebook, ou un PDF enregistré depuis la page web.',
      );
}

/// Fichier Markdown sans texte (US-37 CA-3).
class FichierVide extends RessourceRefusee {
  const FichierVide() : super('Refusé : ce fichier Markdown est vide.');
}

/// Fichier déjà présent dans le module (US-03 CA-8, RG-52).
class DejaDansLeModule extends RessourceRefusee {
  const DejaDansLeModule() : super('Refusé : ce fichier est déjà dans ce module.');
}

/// Extensions acceptées pour chaque type de ressource (RG-04) ; Markdown depuis US-37.
const extensionsAcceptees = {
  'pdf': ['.pdf'],
  'notebook': ['.ipynb'],
  'markdown': ['.md', '.markdown'],
};

/// Type de ressource d'un fichier, reconnu à son extension (décision de l'utilisateur, 26/11/2026 : on ne choisit
/// plus le type avant d'ouvrir le sélecteur) ; null si le format n'est pas accepté (CA-6).
String? typeDuFichier(String nomFichier) {
  final nom = nomFichier.toLowerCase();
  for (final MapEntry(key: code, value: extensions) in extensionsAcceptees.entries) {
    if (extensions.any(nom.endsWith)) return code;
  }
  return null;
}

/// Moins de 50 caractères par page en moyenne : pas de texte exploitable (T-07, règle 6).
const caracteresParPageMinimum = 50;

/// Lit le fichier [octets] choisi pour le type [codeType] et le découpe en sections.
/// Lève [FormatNonAccepte] ou [SansTexteExploitable].
RessourceLue lireRessource({required String codeType, required String nomFichier, required Uint8List octets}) {
  final extensions = extensionsAcceptees[codeType];
  if (extensions == null || !extensions.any(nomFichier.toLowerCase().endsWith)) throw const FormatNonAccepte();
  final sections = switch (codeType) {
    'pdf' => _decouperPdf(octets, nomFichier),
    'markdown' => _decouperMarkdown(octets, nomFichier),
    _ => _decouperNotebook(octets, nomFichier),
  };
  final numerotees = [
    for (var i = 0; i < sections.length; i++)
      SectionLue(
        rang: i + 1,
        niveau: sections[i].niveau,
        titre: sections[i].titre,
        contenu: sections[i].texte.toString().trim(),
      ),
  ];
  final contenu = numerotees.map((s) => s.niveau == 0 ? s.contenu : '${s.titre}\n${s.contenu}').join('\n\n').trim();
  return RessourceLue(codeType: codeType, nomFichier: nomFichier, contenu: contenu, sections: numerotees);
}

class _Section {
  _Section(this.niveau, this.titre);
  final int niveau;
  String titre;
  final texte = StringBuffer();
}

/// Garde les sections qui ont un titre ou du texte ; un document sans titre repéré forme une seule section (CA-5).
List<_Section> _garder(List<_Section> sections) =>
    sections.where((s) => s.niveau > 0 || s.texte.toString().trim().isNotEmpty).toList();

// ------------------------------------------------------------------------------------------------- PDF

class _Ligne {
  _Ligne(this.page, this.haut, this.gauche, this.taille, this.gras, this.texte);
  final int page;
  final double haut, gauche, taille;
  final bool gras;
  final String texte;
}

List<_Section> _decouperPdf(Uint8List octets, String nomFichier) {
  final PdfDocument doc;
  try {
    doc = PdfDocument(inputBytes: octets);
  } catch (_) {
    throw const FormatNonAccepte();
  }
  try {
    final lignes = _lireLignes(doc);
    final caracteres = lignes.fold<int>(0, (n, l) => n + l.texte.length);
    if (lignes.isEmpty || caracteres < caracteresParPageMinimum * doc.pages.count) throw const SansTexteExploitable();
    return _decouperLignes(lignes, nomFichier);
  } finally {
    doc.dispose();
  }
}

/// Lignes triées par page, puis de haut en bas et de gauche à droite (règle 3). Les morceaux qui se chevauchent en
/// hauteur forment une seule ligne (règle 7) : un indice de formule, un peu plus bas que sa ligne, y est recollé au
/// lieu de former une ligne à part. Gras et taille se jugent mot par mot, sur les mots qui ont des lettres
/// (règle 1) ; le texte est recollé d'après l'écart réel entre les mots (règle 2). Les caractères que la police
/// n'a pas su traduire (« \uFFFD ») sont retirés.
List<_Ligne> _lireLignes(PdfDocument doc) {
  final morceaux = <(int, Rect, List<TextWord>)>[
    for (final l in PdfTextExtractor(doc).extractTextLines())
      if (l.wordCollection.any((m) => m.text.trim().isNotEmpty))
        (l.pageIndex, l.bounds, l.wordCollection.where((m) => m.text.trim().isNotEmpty).toList()),
  ]..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.top.compareTo(b.$2.top));

  // Regroupe les morceaux d'une même ligne : même page, et un chevauchement en hauteur d'au moins 30 % du plus petit.
  final groupes = <(int, Rect, List<TextWord>)>[];
  for (final m in morceaux) {
    final dernier = groupes.isEmpty ? null : groupes.last;
    if (dernier != null && dernier.$1 == m.$1) {
      final bande = dernier.$2;
      final chevauchement = math.min(bande.bottom, m.$2.bottom) - math.max(bande.top, m.$2.top);
      if (chevauchement > 0.3 * math.min(bande.height, m.$2.height)) {
        // La bande de la ligne reste celle du plus haut morceau (le texte principal), pour ne pas s'étendre.
        groupes.last = (m.$1, m.$2.height > bande.height ? m.$2 : bande, [...dernier.$3, ...m.$3]);
        continue;
      }
    }
    groupes.add(m);
  }

  final lignes = <_Ligne>[];
  for (final (page, bande, mots0) in groupes) {
    // De gauche à droite ; à même position, de haut en bas (le numérateur d'une fraction avant son dénominateur).
    final mots = [...mots0]
      ..sort((a, b) {
        final gauche = a.bounds.left.compareTo(b.bounds.left);
        return (a.bounds.left - b.bounds.left).abs() > 1 ? gauche : a.bounds.top.compareTo(b.bounds.top);
      });
    final texte = StringBuffer(mots.first.text.trim());
    for (var i = 1; i < mots.length; i++) {
      final (avant, mot) = (mots[i - 1].bounds, mots[i].bounds);
      // Deux mots l'un sous l'autre, qui se recouvrent en largeur : une fraction (« 1/4 » et non « 14 »).
      final superposes =
          mot.left < avant.right - 1 && (mot.top - avant.top).abs() > .5 * math.min(mot.height, avant.height);
      if (superposes) {
        texte.write('/');
      } else if (mot.left - avant.right > 0.2 * mots[i].fontSize) {
        texte.write(' ');
      }
      texte.write(mots[i].text.trim());
    }
    final propre = texteLisible(texte.toString()).trim();
    if (propre.isEmpty) continue;
    bool motGras(TextWord m) => m.fontStyle.contains(PdfFontStyle.bold) || m.fontName.toLowerCase().contains('bold');
    final lettres = mots.where((m) => RegExp(r'[A-Za-zÀ-ÿ0-9]').hasMatch(m.text)).toList();
    final gras = lettres.isNotEmpty && lettres.where(motGras).length * 2 > lettres.length;
    final taille = mots.map((m) => m.fontSize).reduce((a, b) => a > b ? a : b);
    lignes.add(_Ligne(page, bande.top, mots.first.bounds.left, taille, gras, propre));
  }
  lignes.sort((a, b) {
    if (a.page != b.page) return a.page.compareTo(b.page);
    if ((a.haut - b.haut).abs() > 2) return a.haut.compareTo(b.haut);
    return a.gauche.compareTo(b.gauche);
  });
  return lignes;
}

/// Répare le texte qu'extrait la bibliothèque PDF (règle 7) : elle abîme les lettres mathématiques (𝑒, 𝑦, 𝑍…),
/// écrites en deux unités de code, en perdant le haut de la seconde (« \uD835\u0C52 » au lieu de « \uD835\uDC52 ») ;
/// on la rétablit. Les unités orphelines qui restent et les caractères « \uFFFD » sont retirés.
String texteLisible(String brut) {
  final unites = brut.codeUnits;
  final sortie = <int>[];
  for (var i = 0; i < unites.length; i++) {
    final u = unites[i];
    if (u >= 0xD800 && u <= 0xDBFF) {
      final suivante = i + 1 < unites.length ? unites[i + 1] : -1;
      final reparee = suivante >= 0xDC00 && suivante <= 0xDFFF ? suivante : suivante | 0xD000;
      if (suivante >= 0 && reparee >= 0xDC00 && reparee <= 0xDFFF) {
        sortie.addAll([u, reparee]);
        i++;
      }
      continue;
    }
    if ((u >= 0xDC00 && u <= 0xDFFF) || u == 0xFFFD) continue;
    sortie.add(u);
  }
  return String.fromCharCodes(sortie);
}

/// Taille du corps : parmi les tailles qui portent au moins 20 % des caractères, la plus grande (règle 4).
double _tailleDuCorps(List<_Ligne> lignes) {
  final compte = <double, int>{};
  var total = 0;
  for (final l in lignes) {
    compte[l.taille] = (compte[l.taille] ?? 0) + l.texte.length;
    total += l.texte.length;
  }
  return compte.entries.where((e) => e.value >= 0.2 * total).map((e) => e.key).reduce((a, b) => a > b ? a : b);
}

/// Un titre est une ligne en gras plus grande que le corps ; son niveau suit sa taille ; deux lignes de titre
/// consécutives de même niveau forment un seul titre (règle 5).
List<_Section> _decouperLignes(List<_Ligne> lignes, String nomFichier) {
  final corps = _tailleDuCorps(lignes);
  bool estTitre(_Ligne l) => l.gras && l.taille > corps + 1;
  final tailles = lignes.where(estTitre).map((l) => l.taille).toSet().toList()..sort((a, b) => b.compareTo(a));
  final sections = [_Section(0, nomFichier)];
  for (final l in lignes) {
    if (estTitre(l)) {
      final niveau = tailles.indexOf(l.taille) + 1;
      final derniere = sections.last;
      if (derniere.texte.isEmpty && derniere.niveau == niveau) {
        derniere.titre = '${derniere.titre} ${l.texte}';
      } else {
        sections.add(_Section(niveau, l.texte));
      }
    } else {
      sections.last.texte.writeln(l.texte);
    }
  }
  return _garder(sections);
}

// --------------------------------------------------------------------------------------------- Notebook

final _titreMarkdown = RegExp(r'^(#{1,6})\s+(.+?)\s*#*\s*$');

/// Un notebook est un JSON : ses cellules Markdown et code sont lues dans l'ordre ; une ligne Markdown qui commence
/// par # ouvre une section de ce niveau ; les sorties des cellules sont ignorées.
/// Un fichier Markdown (US-37) : ses sections suivent ses lignes de titre, comme les cellules Markdown d'un notebook
/// (US-03 CA-4) ; un « # » dans un bloc de code (entre « ``` » ou « ~~~ ») n'est pas un titre (CA-2).
List<_Section> _decouperMarkdown(Uint8List octets, String nomFichier) {
  final texte = utf8.decode(octets, allowMalformed: true);
  if (texte.trim().isEmpty) throw const FichierVide();
  final sections = [_Section(0, nomFichier)];
  String? cloture;
  for (final ligne in const LineSplitter().convert(texte)) {
    final debut = ligne.trimLeft();
    if (cloture == null && (debut.startsWith('```') || debut.startsWith('~~~'))) {
      cloture = debut.substring(0, 3);
    } else if (cloture != null && debut.startsWith(cloture)) {
      cloture = null;
    } else if (cloture == null) {
      final titre = _titreMarkdown.firstMatch(ligne);
      if (titre != null) {
        sections.add(_Section(titre.group(1)!.length, titre.group(2)!));
        continue;
      }
    }
    sections.last.texte.writeln(ligne);
  }
  return _garder(sections);
}

List<_Section> _decouperNotebook(Uint8List octets, String nomFichier) {
  final List<Map<String, dynamic>> cellules;
  try {
    final notebook = jsonDecode(utf8.decode(octets, allowMalformed: true));
    cellules = ((notebook as Map<String, dynamic>)['cells'] as List).cast<Map<String, dynamic>>();
  } catch (_) {
    throw const FormatNonAccepte();
  }
  final sections = [_Section(0, nomFichier)];
  for (final cellule in cellules) {
    final source = cellule['source'];
    final texte = source is List ? source.join() : (source ?? '') as String;
    if (cellule['cell_type'] == 'markdown') {
      for (final ligne in const LineSplitter().convert(texte)) {
        final titre = _titreMarkdown.firstMatch(ligne);
        if (titre != null) {
          sections.add(_Section(titre.group(1)!.length, titre.group(2)!));
        } else {
          sections.last.texte.writeln(ligne);
        }
      }
    } else if (cellule['cell_type'] == 'code') {
      sections.last.texte.writeln(texte);
    }
  }
  return _garder(sections);
}

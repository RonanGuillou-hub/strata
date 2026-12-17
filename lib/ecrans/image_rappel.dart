// L'image de la carte du jour dans la notification dépliée du rappel du matin (US-35 CA-5, maquette « Rappel du
// matin », version 2) : dessinée par Strata sur un canevas, au format 2:1 de la grande image d'Android. Une image ne
// se touche pas : pas de bouton ; « Réviser » est un bouton d'Android, sous l'image.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../donnees/rappel.dart';
import '../configuration.dart' show couleursDeTest;
import '../theme/couleurs_strata.dart';
import 'carte_du_jour.dart' show dateCourte, vertBarre;

/// Largeur et hauteur de l'image, en pixels (2:1, comme Android la recadre).
const largeurImageRappel = 1024.0;
const hauteurImageRappel = 512.0;

/// Dessine la carte du jour du rappel [r] : badge « Aujourd'hui » et date, nombre de cartes, barre « à revoir »
/// (ambre) et « nouvelles » (vert) avec le trait de la moitié, légende, cours et durée. Rend un PNG.
Future<Uint8List> dessinerCarteDuJour(RappelPrevu r) async {
  const l = largeurImageRappel, h = hauteurImageRappel, marge = 56.0;
  final enregistreur = ui.PictureRecorder();
  final c = Canvas(enregistreur, const Rect.fromLTWH(0, 0, l, h));

  // Fond : le dégradé marine de la carte du jour.
  c.drawRect(
    const Rect.fromLTWH(0, 0, l, h),
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        const Offset(l, h),
        [
          couleursDeTest ? Color(0xFF8E3BAE) : Color(0xFF1E3F94),
          CouleursStrata.marineCharte,
          couleursDeTest ? Color(0xFF22042B) : Color(0xFF000C2B),
        ],
        const [0, .58, 1],
      ),
  );

  ui.Paragraph texte(
    String s,
    double taille,
    Color couleur, {
    String police = 'Atkinson Hyperlegible',
    bool gras = false,
  }) {
    final b = ui.ParagraphBuilder(ui.ParagraphStyle(fontFamily: police, fontSize: taille, maxLines: 1, ellipsis: '…'))
      ..pushStyle(
        ui.TextStyle(color: couleur, fontFamily: police, fontSize: taille, fontWeight: gras ? FontWeight.w700 : null),
      )
      ..addText(s);
    return b.build()..layout(const ui.ParagraphConstraints(width: l - 2 * marge));
  }

  // Badge « Aujourd'hui » (ambre plein, texte marine) et date.
  final badge = texte('Aujourd’hui', 30, CouleursStrata.marineCharte, gras: true);
  final badgeRect = RRect.fromRectAndRadius(
    Rect.fromLTWH(marge, 44, badge.longestLine + 44, 52),
    const Radius.circular(26),
  );
  c.drawRRect(badgeRect, Paint()..color = CouleursStrata.ambre);
  c.drawParagraph(badge, Offset(marge + 22, 44 + (52 - badge.height) / 2));
  final date = texte(dateCourte(r.quand), 30, const Color(0xCCFFFFFF), gras: true);
  c.drawParagraph(date, Offset(badgeRect.right + 22, 44 + (52 - date.height) / 2));

  // Le nombre de cartes, en grand.
  final nombre = texte('${r.total}', 124, Colors.white, police: 'Didact Gothic');
  c.drawParagraph(nombre, const Offset(marge, 112));
  final unite = texte(
    r.total > 1 ? 'cartes à réviser' : 'carte à réviser',
    42,
    const Color(0xE6FFFFFF),
    police: 'Didact Gothic',
  );
  c.drawParagraph(
    unite,
    Offset(marge + nombre.longestLine + 24, 112 + nombre.alphabeticBaseline - unite.alphabeticBaseline),
  );

  // La barre : à revoir (ambre), puis nouvelles (vert), et le trait de la moitié.
  const barreY = 276.0, barreH = 22.0, ecart = 6.0;
  final total = r.total == 0 ? 1 : r.total;
  final largeurBarre = l - 2 * marge;
  final ambre = r.aRevoir == 0 ? 0.0 : (largeurBarre - (r.nouvelles == 0 ? 0 : ecart)) * r.aRevoir / total;
  if (r.aRevoir > 0) {
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(marge, barreY, ambre, barreH), const Radius.circular(11)),
      Paint()..color = CouleursStrata.ambre,
    );
  }
  if (r.nouvelles > 0) {
    final x = marge + ambre + (r.aRevoir == 0 ? 0 : ecart);
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, barreY, marge + largeurBarre - x, barreH), const Radius.circular(11)),
      Paint()..color = vertBarre,
    );
  }
  c.drawRect(Rect.fromLTWH(marge + largeurBarre / 2 - 2, barreY - 8, 4, barreH + 16), Paint()..color = Colors.white);

  // La légende, puis les cours et la durée.
  var x = marge;
  for (final (n, mot, couleur) in [
    (r.aRevoir, 'à revoir', CouleursStrata.ambre),
    (r.nouvelles, r.nouvelles > 1 ? 'nouvelles' : 'nouvelle', vertBarre),
  ]) {
    if (n == 0) continue;
    c.drawCircle(Offset(x + 10, 346), 10, Paint()..color = couleur);
    final t = texte('$n $mot', 30, const Color(0xEBFFFFFF));
    c.drawParagraph(t, Offset(x + 30, 346 - t.height / 2));
    x += 30 + t.longestLine + 40;
  }
  final cours = [for (final (nom, n) in r.parCours) '$nom $n'].join(' · ');
  final info = texte(r.minutes == null ? cours : '$cours · environ ${r.minutes} min', 30, const Color(0xCCFFFFFF));
  c.drawParagraph(info, const Offset(marge, 410));

  final image = await enregistreur.endRecording().toImage(largeurImageRappel.toInt(), hauteurImageRappel.toInt());
  final octets = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return octets!.buffer.asUint8List();
}

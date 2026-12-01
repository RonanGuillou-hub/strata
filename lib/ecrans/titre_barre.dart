// Titre de la barre du haut, avec un sous-titre facultatif (onglet Cours, liste des modules, US-29 et US-30 ;
// écrans d'un module, avec le nom du cours, US-25 CA-7) : même forme partout.
import 'package:material_ui/material_ui.dart';

/// Couleur du sous-titre, sur le marine de la barre (11,5:1).
const couleurSousTitre = Color(0xFFC9D3EE);

class TitreBarre extends StatelessWidget {
  const TitreBarre(this.titre, {super.key, this.sousTitre, this.cleSousTitre, this.style, this.lecture});

  final String titre;
  final String? sousTitre;

  /// Clé du sous-titre, pour les tests.
  final Key? cleSousTitre;

  /// Style du titre ; par défaut, celui de la barre.
  final TextStyle? style;

  /// Ce que lit le lecteur d'écran, à la place du titre et du sous-titre (« Numpy, cours Python »).
  final String? lecture;

  @override
  Widget build(BuildContext context) {
    final colonne = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(titre, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
        if (sousTitre case final sous?)
          Text(
            sous,
            key: cleSousTitre,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, color: couleurSousTitre),
          ),
      ],
    );
    final texte = lecture;
    return texte == null ? colonne : Semantics(label: texte, header: true, excludeSemantics: true, child: colonne);
  }
}

/// Le titre d'un écran de module : son nom, et le nom de son cours en sous-titre (US-25 CA-7).
class TitreModule extends StatelessWidget {
  const TitreModule(this.titre, {super.key, this.nomCours});
  final String titre;
  final String? nomCours;

  @override
  Widget build(BuildContext context) => TitreBarre(
    titre,
    sousTitre: nomCours,
    cleSousTitre: const ValueKey('sous-titre-cours'),
    lecture: nomCours == null ? null : '$titre, cours $nomCours',
  );
}

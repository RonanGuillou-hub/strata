import 'package:material_ui/material_ui.dart';

import '../configuration.dart' show couleursDeTest;

/// Couleurs de Strata, tirées du design system (version 8), lui-même aligné sur la charte
/// « Strata – Identité visuelle (logo et charte) ».
abstract final class CouleursStrata {
  /// Fond des écrans.
  static const blanc = Color(0xFFFFFFFF);

  /// Gris clair : fonds de bloc, cartes, lignes alternées.
  static const grisClair = Color(0xFFF2F2F2);

  /// Texte courant (12,6:1 sur blanc).
  static const texte = Color(0xFF333333);

  /// Gris des légendes : contraste faible (3,95:1), réservé au texte de 18 px et plus.
  static const gris = Color(0xFF808080);

  /// Filets et bordures.
  static const filet = Color(0xFFD0D0D0);

  /// Trait entre deux lignes d'un même bloc (informations, réglages, mots, ressources) : à peine visible, plus léger
  /// que le contour du bloc (demande de l'utilisateur, 10/12/2026).
  static const filetLeger = Color(0xFFECECEC);

  /// Gris moyen : bande d'un module en préparation (3,4:1 sur blanc, au-dessus des 3:1 voulus pour un élément
  /// graphique, ENF-05 ; le filet n'atteignait que 1,5:1). Maquette de la ligne de module, version 12 (26/11/2026).
  static const grisMoyen = Color(0xFF8C8C8C);

  /// Marine, couleur de Strata : titres, liens, bouton principal, état « débloqué ».
  static const marine = couleursDeTest ? Color(0xFF4A0E5C) : Color(0xFF001749);

  /// Ambre, accent : toque, étoiles, chiffre clé. Jamais en texte sur blanc.
  static const ambre = Color(0xFFFFB000);

  /// Vert vif : réussite, validation, états « validé » et « maîtrisé ». Jamais en texte sur blanc.
  static const vertVif = Color(0xFF2BB34A);

  /// Orange (hors charte) : trophée de l'état « à consolider » (maquette d'US-02 validée le 24/11/2026).
  /// Foncé à la revue du sprint 1 (25/11) pour atteindre 3,5:1 sur blanc, au-dessus des 3:1 voulus pour une icône
  /// (ENF-05) ; l'ancien #E8890C n'atteignait que 2,6:1.
  static const orange = Color(0xFFCC7400);

  /// Rouge d'erreur (hors charte) : rejet, clé d'accès refusée.
  static const danger = Color(0xFFC2412B);

  /// Fond rouge clair d'une ligne refusée dans une liste (fichier refusé, erreur de génération).
  static const dangerClair = Color(0xFFFDF3F1);

  /// Rouge foncé du texte posé sur [dangerClair] (7,7:1).
  static const dangerFonce = Color(0xFF8F2A18);

  // Fonds pâles des étiquettes d'état (design system version 13, maquette de l'écran Module, 25/11/2026) :
  // une étiquette d'état ne ressemble jamais à un bouton ; texte et icône marine posés dessus (14:1 et plus).
  /// En préparation, bloqué.
  static const etatGris = Color(0xFFF2F2F2);

  /// Généré.
  static const etatAmbre = Color(0xFFFFF1CC);

  /// Validé, maîtrisé.
  static const etatVert = Color(0xFFDFF4E4);

  /// Débloqué.
  static const etatBleu = couleursDeTest ? Color(0xFFF3E6F7) : Color(0xFFE6EBF5);

  /// À consolider.
  static const etatOrange = Color(0xFFFCEBD5);

  /// Carte rejetée (liste des cartes, US-09) : rouge clair, texte marine (12,7:1) ; demande de l'utilisateur du
  /// 1/12/2026, seule couleur rouge hors des erreurs.
  static const etatRouge = Color(0xFFFBD5CF);

  // Écran Vérification (maquette validée le 27/11/2026, US-07).

  /// Vert foncé de la coche de la bonne proposition d'un QCM (4,4:1, au-dessus des 3:1 d'une icône).
  static const vertFonce = Color(0xFF1F8A38);

  /// Vert pâle des cartes déjà vues, derrière le vert foncé de la rétention (US-28, maquette des cartes vues,
  /// variante A) : 3,1:1 avec le vert foncé (ENF-05).
  static const vertVues = Color(0xFFB5E3C0);

  /// Vert du texte « Bonne réponse » (6,4:1 sur [vertClair]).
  static const vertTexte = Color(0xFF17692B);

  /// Fond vert très pâle de la bonne proposition.
  static const vertClair = Color(0xFFF1FAF3);

  /// Bloc de code : fond, filet et texte (13,9:1).
  static const codeFond = Color(0xFFF2F4F8);
  static const codeFilet = Color(0xFFDDE2EC);
  static const codeTexte = Color(0xFF1F2A44);

  /// Pastille des cartes restant à vérifier, sur la ligne d'un module généré (maquette de la ligne de module,
  /// cas 6) : fond orange pâle, chiffre brun (5,6:1).
  static const orangePale = Color(0xFFFCE6CC);
  static const orangeFonce = Color(0xFF8A4B00);

  /// Jauge de la vérification sur la ligne d'un module généré : l'ambre de la bande, plus foncé pour se détacher
  /// du gris clair (3,9:1 ; maquette de la ligne de module, version 18).
  static const ambreFonce = Color(0xFFA86E00);

  /// Étiquette des cartes du jour sur la ligne d'un module (maquette de la ligne de module) : rose pâle, chiffre
  /// rouge foncé (6,8:1), distinct du rouge des erreurs.
  static const alerteFond = Color(0xFFFDE2DD);
  static const alerteTexte = dangerFonce;

  /// Texte secondaire d'une ligne (« À jour », « Sans carte ») : 6,7:1 sur blanc.
  static const texteSecondaire = Color(0xFF5C5C5C);
}

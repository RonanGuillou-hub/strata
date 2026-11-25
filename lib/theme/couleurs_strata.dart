import 'package:material_ui/material_ui.dart';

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

  /// Marine, couleur de Strata : titres, liens, bouton principal, état « débloqué ».
  static const marine = Color(0xFF001749);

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
}

// Le texte qu'une autre application partage avec Strata (US-55), ou le fichier qu'elle lui ouvre ou partage (US-86).
// Code natif : PartageActivity.kt, MainActivity.kt.
import 'dart:io';

import 'package:flutter/services.dart';

class Partage {
  const Partage();
  static const _canal = MethodChannel('strata/partage');

  /// Appelle [arrive] quand un texte est partagé, l'application déjà ouverte.
  void ecouter(void Function() arrive) => _canal.setMethodCallHandler((appel) async {
    if (appel.method == 'arrive') arrive();
  });

  /// Le texte partagé, une seule fois ; null s'il n'y en a pas (ou hors d'Android, comme dans les tests).
  Future<String?> prendre() => _appeler<String>('prendre');

  /// Le fichier reçu, une seule fois : son nom et son contenu ; null s'il n'y en a pas. La copie est effacée.
  Future<({String nom, Uint8List octets})?> prendreFichier() async {
    final Map<String, String>? f;
    try {
      f = await _canal.invokeMapMethod<String, String>('prendreFichier');
    } on MissingPluginException {
      return null; // hors d'Android, comme dans les tests
    } on PlatformException {
      return null;
    }
    if (f == null) return null;
    final copie = File(f['chemin']!);
    try {
      return (nom: f['nom']!, octets: await copie.readAsBytes());
    } on FileSystemException {
      return null;
    } finally {
      if (copie.existsSync()) copie.deleteSync();
    }
  }

  /// Revient à l'application d'où venait le texte, avec un [message] d'Android par-dessus.
  Future<void> fermer([String? message]) => _appeler<bool>('fermer', {'message': message});

  Future<T?> _appeler<T>(String methode, [Map<String, String?>? arguments]) async {
    try {
      return await _canal.invokeMethod<T>(methode, arguments);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}

// US-79 : le menu de sélection d'une carte, sans l'entrée qu'Android y met pour Strata elle-même.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strata/ecrans/selection_mot.dart';

void main() {
  test('US-79 CA-6 : dans Strata, l’entrée « Ajouter dans Strata » d’Android est retirée, les autres restent', () {
    ContextMenuButtonItem entree(String libelle) => ContextMenuButtonItem(label: libelle, onPressed: () {});
    final menu = sansEntreeDeStrata([
      entree('Copier'),
      entree('Ajouter dans Strata'),
      entree('Ajouter dans Strata dev'),
      entree('Traduire'),
      ContextMenuButtonItem(type: ContextMenuButtonType.selectAll, onPressed: () {}),
    ]);
    expect([for (final e in menu) e.label ?? e.type.name], ['Copier', 'Traduire', 'selectAll']);
  });
}

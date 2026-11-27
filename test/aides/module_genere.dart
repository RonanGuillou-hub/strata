// Aide commune aux tests de la vérification (US-07) : un module généré de trois cartes, sans appeler le service d'IA.
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/depot_generations.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/donnees/lecture_ressources.dart';

/// Crée le module [nom] dans le cours, avec un notebook de deux sections, et le génère : un QCM (palier
/// intermédiaire), puis deux questions ouvertes (palier simple), dont la dernière a du code dans son éclaircissement.
Future<int> creerModuleGenere(Database base, int coursId, String nom) async {
  final id = (await DepotModules(base).creer(coursId: coursId, nom: nom)).id;
  await DepotRessources(base).ajouter(
    id,
    const RessourceLue(
      codeType: 'notebook',
      nomFichier: '03-Preprocessing_with_sklearn.ipynb',
      contenu: 'Texte',
      sections: [
        SectionLue(rang: 1, niveau: 1, titre: 'Train-test splitting', contenu: 'Before doing any preprocessing…'),
        SectionLue(rang: 2, niveau: 1, titre: 'Model training', contenu: 'model.fit(X_train, Y_train)'),
      ],
    ),
  );
  final generations = DepotGenerations(base);
  final sections = await generations.sections(id);
  final g = await generations.commencer(moduleId: id, serviceIa: 'claude-opus-5-5');
  await generations.terminer(
    g,
    serviceIa: 'claude-opus-5-5',
    cartes: [
      CarteGeneree(
        section: sections[0],
        type: 'qcm',
        question: 'À quel moment faut-il faire le train/test split ?',
        reponse: 'Avant toute transformation',
        propositions: const ['Après l’imputation', 'Avant toute transformation', 'Après la standardisation', 'Jamais'],
        palier: 'intermediaire',
        eclaircissement: 'En savoir plus : les suppressions faites avec pandas peuvent précéder le découpage.',
      ),
      CarteGeneree(
        section: sections[1],
        type: 'question_ouverte',
        question: 'Question 2 ?',
        reponse: 'Réponse 2',
        propositions: null,
        palier: 'simple',
        eclaircissement: 'Éclaircissement 2',
      ),
      CarteGeneree(
        section: sections[1],
        type: 'question_ouverte',
        question: 'Question 3 ?',
        reponse: 'Réponse 3',
        propositions: null,
        palier: 'simple',
        eclaircissement: 'En savoir plus : un exemple.\n```python\ntrain_test_split(X, Y, random_state=0)\n```',
      ),
    ],
  );
  return id;
}

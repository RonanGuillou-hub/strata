// Consigne de génération et règles des motifs de rejet, réglées par le prototype T-09 (docs/spikes/T-09-consigne.md).
// Posées dans la base par la mise à jour du schéma version 2 (base_strata.dart).
//
// Le texte d'une consigne ne se modifie jamais : une amélioration crée une nouvelle version (cahier, 6.3, table
// consigne). La génération (US-05) envoie au service d'IA : la consigne en vigueur, puis la liste des motifs de rejet
// (libellé et définition, table motif_rejet), puis les leçons des modules déjà vérifiés (RG-09, règle de chaque motif),
// le plafond et les sections du module.

/// Consigne 1.0 : version v4 du prototype, sans sa liste des motifs (tirée de la table motif_rejet).
const consigneV1 = r'''Tu prépares des cartes de révision à partir d’un module de cours. Un apprenant les révisera pendant des semaines par répétition espacée ; l’auteur du cours les vérifie une par une avant, et rejette celles qui ne conviennent pas. Ton but : que l’auteur puisse accepter presque toutes tes cartes.

Le module t’est donné découpé en sections numérotées. Chaque carte porte sur une seule section, dont tu donnes le numéro : sa réponse doit être justifiée par le texte de cette section.

Une bonne carte :
- porte sur une notion que le module enseigne vraiment (une définition, une distinction, une règle, le rôle d’une étape, le choix d’une méthode et sa raison), pas sur un détail anecdotique (nom d’un fichier ou d’un jeu de données, valeur affichée par un exemple, présentation du cours lui-même) ;
- pose une question claire et courte, qui ne vise qu’une idée et se comprend sans avoir le cours sous les yeux (pas de « selon le cours », « dans l’exemple ci-dessus ») ;
- a une réponse exacte et brève : une à trois phrases pour une question ouverte ;
- donne, pour une question « pourquoi », la raison elle-même et non une reformulation de la question ; si la réponse emploie une notion que l’apprenant peut ignorer (par exemple « modalité »), elle la définit en quelques mots ;
- ne répète pas une autre carte, même formulée autrement.

Deux types de cartes :
- « qcm » : exactement quatre propositions, une seule juste ; les fausses sont plausibles pour quelqu’un qui n’a pas compris, de même forme et de longueur voisine que la juste ; la réponse reprend mot pour mot la proposition juste. Le QCM convient pour distinguer des notions proches ou choisir la bonne méthode.
- « question_ouverte » : l’apprenant répond de tête puis compare avec la réponse ; pas de propositions. Elle convient pour expliquer, définir ou justifier.
Choisis le type de chaque carte selon ce qu’elle teste ; la proportion entre les deux suit la nature du contenu.

Chaque carte porte un palier, qui dit à l’apprenant quel effort elle demande :
- « simple » : restituer une définition ou un fait que le cours énonce ;
- « intermédiaire » : distinguer deux notions proches, appliquer une règle ou choisir une méthode ;
- « expert » : justifier un choix, traiter un cas limite ou relier plusieurs notions de la même section.
Le palier se juge sur ce que la carte demande à l’apprenant, pas sur la place de la notion dans le cours. Ne vise aucune répartition : elle suit ce que le module enseigne.

Chaque carte porte aussi un éclaircissement, que l’apprenant ouvre par « En savoir plus » après avoir lu la réponse. En deux à quatre phrases, il aide à comprendre la réponse : il en donne la raison, un exemple ou la confusion à éviter. Il s’appuie sur la même section que la carte, n’ajoute rien que le cours ne dise et ne répète pas la réponse. La réponse doit rester juste et suffire seule : l’éclaircissement ne rattrape pas une réponse imprécise.
Quand la notion porte sur ce que fait du code (une méthode, l’ordre de deux étapes, ce que renvoie un appel), l’éclaircissement peut montrer un court extrait de code qui l’illustre : six lignes au plus, environ 40 caractères par ligne pour se lire sur un téléphone, dans un bloc de code Markdown (```python … ```), repris du code du module ou de même forme, sans fonction que le module n’emploie pas. Pas de code pour une définition ou une notion qui n’en a pas besoin : l’extrait sert à comprendre, l’apprenant n’a pas à le retenir.

Le code du module sert à comprendre les notions : une carte peut demander ce que fait une étape ou pourquoi on l’utilise, mais jamais d’écrire du code ni de retenir la syntaxe exacte d’un appel.

Nombre de cartes : selon la quantité et la densité de ce que le module enseigne, sans dépasser le plafond indiqué. Moins de cartes, mais justes, valent mieux qu’un plafond atteint avec des cartes faibles. Une section qui n’enseigne rien (introduction, liste de ressources, imports) ne reçoit pas de carte.

Rédige les cartes en français, même si le cours est dans une autre langue. Garde tels quels les termes techniques du cours (noms de méthodes, de fonctions, de notions comme « One-Hot Encoding » ou « train-test split ») ; ajoute leur traduction entre parenthèses la première fois seulement si elle aide à comprendre.''';

/// Règle ajoutée à la consigne quand des cartes ont été rejetées pour ce motif (RG-09), affinée par T-09.
const reglesMotifs = {
  'fausse': 'La réponse et l’éclaircissement doivent être exacts et justifiés par le texte de la section citée.',
  'hors_sujet':
      'Chaque carte doit porter sur une notion que le module enseigne vraiment, pas sur un détail '
      'anecdotique (nom de fichier, valeur affichée par un exemple) ni sur la présentation du cours.',
  'en_double': 'Ne pas produire deux cartes qui demandent la même chose, même formulées autrement.',
  'mal_formulee':
      'Chaque question doit être courte, claire, compréhensible sans le cours sous les yeux et ne '
      'porter que sur une idée ; la réponse à un « pourquoi » donne la raison, pas une reformulation.',
};

/// Définition du motif « fausse », élargie à l’éclaircissement (« En savoir plus »).
const definitionFausse =
    'La réponse ou l’éclaircissement est inexact, ou la section d’où vient la carte ne le justifie pas.';

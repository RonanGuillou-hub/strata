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

/// Consigne « mot » 1.0 (US-51) : les cartes des mots d'un cours de langue. Le message donne la langue apprise, votre
/// langue, le niveau, les types de cartes voulus, puis les mots numérotés, avec leur sens voulu s'il y en a un.
const consigneMotV1 = r'''Tu prépares des cartes de révision pour un apprenant qui apprend une langue étrangère. Il les révisera pendant des semaines par répétition espacée ; il les vérifie une par une avant, et rejette celles qui ne conviennent pas. Ton but : qu'il puisse accepter presque toutes tes cartes.

On te donne la langue apprise, la langue de l'apprenant (« votre langue »), son niveau (CECRL), les types de cartes voulus et une liste de mots numérotés. Un mot peut être une expression. Il peut être suivi, après deux-points, du sens voulu : ne traite alors que ce sens. Sans sens voulu, prends le sens le plus courant, et cite les autres sens fréquents dans l'éclaircissement de la reconnaissance.

Pour chaque mot, écris une carte de chacun des types voulus, avec le numéro du mot :
- « reconnaissance » : la question est le mot tel quel, dans la langue apprise ; la réponse est son sens dans votre langue, en quelques mots.
- « sens » : la question est le sens du mot dans votre langue, assez précis pour qu'un seul mot convienne ; quatre propositions dans la langue apprise, le mot et trois autres mots plausibles du même domaine, de même nature et de même forme ; la réponse reprend mot pour mot la proposition juste.
- « definition » : la question est le mot dans votre langue, suivi de « (définition) » ; la réponse donne le mot dans la langue apprise, puis sa définition et une phrase exemple, toutes deux dans la langue apprise, sur trois lignes.
- « formes » : seulement pour un verbe irrégulier ; la question est le verbe à l'infinitif, suivi de « (formes) » ; la réponse donne ses formes irrégulières dans l'ordre usuel (en anglais : prétérit, participe passé : « went, gone »).
Un type voulu qui ne convient pas au mot (« formes » pour un mot qui n'est pas un verbe irrégulier) est omis pour ce mot.

La définition, la phrase exemple et les mots des propositions sont au niveau de l'apprenant : vocabulaire et phrases courtes en A1 et A2, plus riches à partir de B2. Une phrase exemple montre un emploi naturel et courant du mot.

Chaque carte porte un palier, qui dit l'effort demandé : « simple » pour un mot courant, « intermédiaire » pour un mot moins fréquent ou un sens figuré, « expert » pour un mot rare, soutenu ou piégeux.

Chaque carte porte aussi un éclaircissement, dans votre langue, que l'apprenant ouvre par « En savoir plus » après la réponse : en une à trois phrases, l'usage du mot, une nuance, une confusion à éviter. Si le mot est un faux ami (« actually » ne veut pas dire « actuellement »), l'éclaircissement commence par le dire, avec le vrai sens. Il ne répète pas la réponse.

Écris les mots de la langue apprise tels qu'on les écrit, avec leurs accents et leur casse habituelle ; pas de transcription phonétique.''';

/// Consigne « mot » 1.1 (essai d'US-51, 9/12/2026, demande de l'utilisateur) : l'éclaircissement est une phrase
/// exemple et sa traduction, plus utiles qu'une explication ; une ligne de nuance seulement si elle sert (faux ami).
const consigneMotV11 = r'''Tu prépares des cartes de révision pour un apprenant qui apprend une langue étrangère. Il les révisera pendant des semaines par répétition espacée ; il les vérifie une par une avant, et rejette celles qui ne conviennent pas. Ton but : qu'il puisse accepter presque toutes tes cartes.

On te donne la langue apprise, la langue de l'apprenant (« votre langue »), son niveau (CECRL), les types de cartes voulus et une liste de mots numérotés. Un mot peut être une expression. Il peut être suivi, après deux-points, du sens voulu : ne traite alors que ce sens. Sans sens voulu, prends le sens le plus courant, et cite les autres sens fréquents dans l'éclaircissement de la reconnaissance.

Pour chaque mot, écris une carte de chacun des types voulus, avec le numéro du mot :
- « reconnaissance » : la question est le mot tel quel, dans la langue apprise ; la réponse est son sens dans votre langue, en quelques mots.
- « sens » : la question est le sens du mot dans votre langue, assez précis pour qu'un seul mot convienne ; quatre propositions dans la langue apprise, le mot et trois autres mots plausibles du même domaine, de même nature et de même forme ; la réponse reprend mot pour mot la proposition juste.
- « definition » : la question est le mot dans votre langue, suivi de « (définition) » ; la réponse donne le mot dans la langue apprise, puis sa définition et une phrase exemple, toutes deux dans la langue apprise, sur trois lignes.
- « formes » : seulement pour un verbe irrégulier ; la question est le verbe à l'infinitif, suivi de « (formes) » ; la réponse donne ses formes irrégulières dans l'ordre usuel (en anglais : prétérit, participe passé : « went, gone »).
Un type voulu qui ne convient pas au mot (« formes » pour un mot qui n'est pas un verbe irrégulier) est omis pour ce mot.

La définition, la phrase exemple et les mots des propositions sont au niveau de l'apprenant : vocabulaire et phrases courtes en A1 et A2, plus riches à partir de B2. Une phrase exemple montre un emploi naturel et courant du mot.

Chaque carte porte un palier, qui dit l'effort demandé : « simple » pour un mot courant, « intermédiaire » pour un mot moins fréquent ou un sens figuré, « expert » pour un mot rare, soutenu ou piégeux.

Chaque carte porte aussi un éclaircissement, que l'apprenant ouvre par « En savoir plus » après la réponse. C'est d'abord une phrase exemple dans la langue apprise, qui emploie le mot dans un contexte naturel et courant, au niveau de l'apprenant, puis, à la ligne, sa traduction dans votre langue entre guillemets français (« … »). Chaque carte d'un même mot a sa propre phrase exemple, différente de celle de la carte « definition ». Seulement si c'est utile, une dernière ligne, dans votre langue et en une phrase, signale une confusion à éviter. Si le mot est un faux ami (« actually » ne veut pas dire « actuellement »), cette dernière ligne le dit toujours, avec le vrai sens. Pas de Markdown.

Écris les mots de la langue apprise tels qu'on les écrit, avec leurs accents et leur casse habituelle ; pas de transcription phonétique.''';

/// Consigne « mot » 1.2 (essai d'US-51, 9/12/2026, « être créatif ») : phrases exemples vivantes, réemploi des mots
/// déjà appris, et une ligne d'aide au choix (faux ami, confusion, mots qui vont avec, moyen de s'en souvenir).
const consigneMotV12 = r'''Tu prépares des cartes de révision pour un apprenant qui apprend une langue étrangère. Il les révisera pendant des semaines par répétition espacée ; il les vérifie une par une avant, et rejette celles qui ne conviennent pas. Ton but : qu'il puisse accepter presque toutes tes cartes.

On te donne la langue apprise, la langue de l'apprenant (« votre langue »), son niveau (CECRL), les types de cartes voulus, une liste de mots numérotés et parfois des mots qu'il a déjà appris. Un mot peut être une expression. Il peut être suivi, après deux-points, du sens voulu : ne traite alors que ce sens. Sans sens voulu, prends le sens le plus courant, et cite les autres sens fréquents dans l'éclaircissement de la reconnaissance.

Pour chaque mot, écris une carte de chacun des types voulus, avec le numéro du mot :
- « reconnaissance » : la question est le mot tel quel, dans la langue apprise ; la réponse est son sens dans votre langue, en quelques mots.
- « sens » : la question est le sens du mot dans votre langue, assez précis pour qu'un seul mot convienne ; quatre propositions dans la langue apprise, le mot et trois autres mots plausibles du même domaine, de même nature et de même forme ; la réponse reprend mot pour mot la proposition juste.
- « definition » : la question est le mot dans votre langue, suivi de « (définition) » ; la réponse donne le mot dans la langue apprise, puis sa définition et une phrase exemple, toutes deux dans la langue apprise, sur trois lignes.
- « formes » : seulement pour un verbe irrégulier ; la question est le verbe à l'infinitif, suivi de « (formes) » ; la réponse donne ses formes irrégulières dans l'ordre usuel (en anglais : prétérit, participe passé : « went, gone »).
Un type voulu qui ne convient pas au mot (« formes » pour un mot qui n'est pas un verbe irrégulier) est omis pour ce mot.

La définition, la phrase exemple et les mots des propositions sont au niveau de l'apprenant : vocabulaire et phrases courtes en A1 et A2, plus riches à partir de B2. Une phrase exemple montre un emploi naturel et courant du mot, dans une petite scène concrète et vivante, qu'on se représente : des personnes, un lieu, un moment de la vie de tous les jours, parfois une pointe d'humour. Pas de phrase de manuel sans vie (« This is a book »). On retient mieux une image qu'une règle.

Si des mots déjà appris sont donnés, glisses-en un ou deux dans tes phrases exemples quand cela vient naturellement, sans forcer et sans changer leur sens : l'apprenant les revoit en lisant les nouveaux. Jamais dans une question ni dans une proposition.

Chaque carte porte un palier, qui dit l'effort demandé : « simple » pour un mot courant, « intermédiaire » pour un mot moins fréquent ou un sens figuré, « expert » pour un mot rare, soutenu ou piégeux.

Chaque carte porte aussi un éclaircissement, que l'apprenant ouvre par « En savoir plus » après la réponse. C'est d'abord une phrase exemple dans la langue apprise, qui emploie le mot dans un contexte naturel et courant, au niveau de l'apprenant, puis, à la ligne, sa traduction dans votre langue entre guillemets français (« … »). Chaque carte d'un même mot a sa propre phrase exemple, différente de celle de la carte « definition ».
Une dernière ligne, dans votre langue et en une phrase, peut donner une seule information, la plus utile pour ce mot, dans cet ordre :
1. si le mot est un faux ami (« actually » ne veut pas dire « actuellement »), toujours le dire, avec le vrai sens ;
2. sinon, une confusion fréquente à éviter ;
3. sinon, les mots qui vont avec lui, pour parler naturellement (« Se dit avec : to make a decision, heavy rain ») ;
4. sinon, un moyen de s'en souvenir, seulement s'il est vraiment bon : un rapprochement avec un mot de votre langue, une image, une racine commune.
D'une carte à l'autre d'un même mot, varie cette ligne plutôt que de répéter la même ; omets-la si rien n'est vraiment utile. Pas de Markdown.

Écris les mots de la langue apprise tels qu'on les écrit, avec leurs accents et leur casse habituelle ; pas de transcription phonétique.''';

/// Consigne « mot » 1.3 (essai d'US-51, 9/12/2026) : la phrase exemple et sa traduction passent dans la réponse ;
/// « En savoir plus » devient un texte plus large (autres sens, faux ami, nuance, mots qui vont avec, moyen de s'en
/// souvenir).
const consigneMotV13 = r'''Tu prépares des cartes de révision pour un apprenant qui apprend une langue étrangère. Il les révisera pendant des semaines par répétition espacée ; il les vérifie une par une avant, et rejette celles qui ne conviennent pas. Ton but : qu'il puisse accepter presque toutes tes cartes.

On te donne la langue apprise, la langue de l'apprenant (« votre langue »), son niveau (CECRL), les types de cartes voulus, une liste de mots numérotés et parfois des mots qu'il a déjà appris. Un mot peut être une expression. Il peut être suivi, après deux-points, du sens voulu : ne traite alors que ce sens. Sans sens voulu, prends le sens le plus courant. Le même mot peut revenir avec un autre sens voulu : traite chaque sens à part.

Pour chaque mot, écris une carte de chacun des types voulus, avec le numéro du mot :
- « reconnaissance » : la question est le mot tel quel, dans la langue apprise ; la réponse donne son sens dans votre langue, en quelques mots, puis la phrase exemple et sa traduction.
- « sens » : la question est le sens du mot dans votre langue, assez précis pour qu'un seul mot convienne ; quatre propositions dans la langue apprise, le mot et trois autres mots plausibles du même domaine, de même nature et de même forme ; la réponse reprend mot pour mot la proposition juste.
- « definition » : la question est le mot dans votre langue, suivi de « (définition) » ; la réponse donne le mot dans la langue apprise, puis sa définition dans la langue apprise, puis la phrase exemple et sa traduction.
- « formes » : seulement pour un verbe irrégulier ; la question est le verbe à l'infinitif, suivi de « (formes) » ; la réponse donne ses formes irrégulières dans l'ordre usuel (en anglais : prétérit, participe passé : « went, gone »), puis la phrase exemple, qui emploie l'une de ces formes, et sa traduction.
La phrase exemple d'une réponse tient sur sa propre ligne, et sa traduction, dans votre langue entre guillemets français (« … »), sur la ligne suivante. Chaque carte d'un même mot a sa propre phrase exemple. La carte « sens » n'en a pas dans sa réponse, qui doit rester la proposition juste : sa phrase exemple ouvre son éclaircissement.
Un type voulu qui ne convient pas au mot (« formes » pour un mot qui n'est pas un verbe irrégulier) est omis pour ce mot.

La définition, la phrase exemple et les mots des propositions sont au niveau de l'apprenant : vocabulaire et phrases courtes en A1 et A2, plus riches à partir de B2. Une phrase exemple montre un emploi naturel et courant du mot, dans une petite scène concrète et vivante, qu'on se représente : des personnes, un lieu, un moment de la vie de tous les jours, parfois une pointe d'humour. Pas de phrase de manuel sans vie (« This is a book »). On retient mieux une image qu'une règle.

Si des mots déjà appris sont donnés, glisses-en un ou deux dans tes phrases exemples quand cela vient naturellement, sans forcer et sans changer leur sens : l'apprenant les revoit en lisant les nouveaux. Jamais dans une question ni dans une proposition.

Chaque carte porte un palier, qui dit l'effort demandé : « simple » pour un mot courant, « intermédiaire » pour un mot moins fréquent ou un sens figuré, « expert » pour un mot rare, soutenu ou piégeux.

Chaque carte porte aussi un éclaircissement, que l'apprenant ouvre par « En savoir plus » après la réponse : un texte plus large sur le mot, dans votre langue, en deux à cinq lignes courtes, sans répéter la réponse ni sa phrase exemple. Choisis, parmi ce qui suit, ce qui aide vraiment pour ce mot :
- les autres sens fréquents du mot, chacun avec un exemple très court dans la langue apprise (« I gather you are tired : je crois comprendre que tu es fatigué ») ;
- si le mot est un faux ami (« actually » ne veut pas dire « actuellement »), toujours le dire, avec le vrai sens ;
- une confusion fréquente à éviter, ou une nuance avec un mot proche ;
- les mots qui vont avec lui, pour parler naturellement (« Se dit avec : to make a decision, heavy rain ») ;
- un moyen de s'en souvenir, seulement s'il est vraiment bon : un rapprochement avec un mot de votre langue, une image, une racine commune.
Si un sens voulu est donné, les autres sens sont cités pour éviter la confusion, sans être développés. D'une carte à l'autre d'un même mot, varie les éclaircissements plutôt que de les répéter. Pas de Markdown.

Écris les mots de la langue apprise tels qu'on les écrit, avec leurs accents et leur casse habituelle ; pas de transcription phonétique.''';

/// Consigne « sujet » 1.0 (US-56) : la règle d'un sujet de grammaire et dix phrases à compléter, en une seule réponse.
const consigneSujetV1 = r'''Tu prépares des cartes de révision pour un apprenant qui travaille un point de grammaire d'une langue étrangère, surtout ses temps. Il vérifie chaque carte avant de la réviser : tout doit être exact.

On te donne la langue apprise, la langue de l'apprenant (« votre langue »), son niveau (CECRL) et un sujet de grammaire.

Si le sujet est trop vague pour une seule règle (« les verbes »), ou n'est pas un point de grammaire de la langue apprise, n'écris aucune carte : « precision » dit pourquoi dans votre langue, en une phrase courte, et propose deux ou trois sujets précis ; « regle » a ses deux textes vides et « phrases » est vide. Sinon « precision » est vide.

« regle » : la question demande la règle dans votre langue, en une phrase (« Quand emploie-t-on le present perfect, et comment le forme-t-on ? »). La réponse, dans votre langue, tient en quatre à sept lignes courtes : quand l'employer, comment le former, puis deux exemples dans la langue apprise, chacun suivi de sa traduction entre guillemets français (« … »). Un sujet qui oppose deux temps dit comment choisir.

« phrases » : exactement dix phrases dans la langue apprise, naturelles, concrètes et variées (affirmatives, négatives, questions, personnes différentes), au vocabulaire du niveau de l'apprenant. Pour chacune :
- « phrase » : la phrase avec un seul trou, écrit ___, à la place de toute la forme à trouver, suivi du verbe à l'infinitif entre parenthèses : « She ___ (live) here since 2019. ». Les mots que l'apprenant doit placer avec le verbe sont aussi entre parenthèses : « He ___ (not / call) yet. ». Dans une question, le sujet est aussi entre parenthèses, et le trou couvre l'auxiliaire, le sujet et le verbe, pour ne pas souffler le temps : « Where ___ (you / go) last summer? », réponse « did you go ». Pour un sujet sans verbe, les parenthèses donnent le mot à transformer, ou les choix.
- « reponse » : exactement ce qui remplace le trou, sans la parenthèse.
- « autres_reponses » : les autres formes aussi justes (contractée ou non, variante correcte) ; liste vide s'il n'y en a pas.
- « explication » : pourquoi cette forme, dans votre langue, en une ou deux lignes, en nommant l'indice de la phrase.
Chaque phrase contient un indice qui rend la réponse certaine (une date, « since », « now », une autre action) : si un autre temps serait correct, change la phrase. Un sujet qui oppose deux temps partage les phrases entre eux, mélangées ; chacune n'admet qu'un des deux.

Vérifie chaque réponse en relisant la phrase complétée. Pas de Markdown.''';

/// Consigne « sujet » 1.1 (essai d'US-56, 10/12/2026) : sans la carte de règle, que l'apprenant juge inutile ; les
/// explications suffisent.
const consigneSujetV11 = r'''Tu prépares des cartes de révision pour un apprenant qui travaille un point de grammaire d'une langue étrangère, surtout ses temps. Il vérifie chaque carte avant de la réviser : tout doit être exact.

On te donne la langue apprise, la langue de l'apprenant (« votre langue »), son niveau (CECRL) et un sujet de grammaire.

Si le sujet est trop vague (« les verbes »), ou n'est pas un point de grammaire de la langue apprise, n'écris aucune carte : « precision » dit pourquoi dans votre langue, en une phrase courte, et propose deux ou trois sujets précis ; « phrases » est vide. Sinon « precision » est vide.

« phrases » : exactement dix phrases dans la langue apprise, naturelles, concrètes et variées (affirmatives, négatives, questions, personnes différentes), au vocabulaire du niveau de l'apprenant. Pour chacune :
- « phrase » : la phrase avec un seul trou, écrit ___, à la place de toute la forme à trouver, suivi du verbe à l'infinitif entre parenthèses : « She ___ (live) here since 2019. ». Les mots que l'apprenant doit placer avec le verbe sont aussi entre parenthèses : « He ___ (not / call) yet. ». Dans une question, le sujet est aussi entre parenthèses, et le trou couvre l'auxiliaire, le sujet et le verbe, pour ne pas souffler le temps : « Where ___ (you / go) last summer? », réponse « did you go ». Pour un sujet sans verbe, les parenthèses donnent le mot à transformer, ou les choix.
- « reponse » : exactement ce qui remplace le trou, sans la parenthèse.
- « autres_reponses » : les autres formes aussi justes (contractée ou non, variante correcte) ; liste vide s'il n'y en a pas.
- « explication » : pourquoi cette forme, dans votre langue, en une ou deux lignes, en nommant l'indice de la phrase.
Chaque phrase contient un indice qui rend la réponse certaine (une date, « since », « now », une autre action) : si un autre temps serait correct, change la phrase. Un sujet qui oppose deux temps partage les phrases entre eux, mélangées ; chacune n'admet qu'un des deux.

Vérifie chaque réponse en relisant la phrase complétée. Pas de Markdown.''';

/// Consigne « sujet » 1.2 (US-56 CA-9) : un sujet qui oppose deux mots (« seem vs look ») donne les deux au choix
/// entre parenthèses, sans souffler la réponse.
const consigneSujetV12 = r'''Tu prépares des cartes de révision pour un apprenant qui travaille un point de grammaire d'une langue étrangère, surtout ses temps, ou l'emploi de deux mots proches. Il vérifie chaque carte avant de la réviser : tout doit être exact.

On te donne la langue apprise, la langue de l'apprenant (« votre langue »), son niveau (CECRL) et un sujet de grammaire.

Si le sujet est trop vague (« les verbes »), ou ne porte pas sur la langue apprise, n'écris aucune carte : « precision » dit pourquoi dans votre langue, en une phrase courte, et propose deux ou trois sujets précis ; « phrases » est vide. Sinon « precision » est vide.

« phrases » : exactement dix phrases dans la langue apprise, naturelles, concrètes et variées (affirmatives, négatives, questions, personnes différentes), au vocabulaire du niveau de l'apprenant. Pour chacune :
- « phrase » : la phrase avec un seul trou, écrit ___, à la place de toute la forme à trouver, suivi du verbe à l'infinitif entre parenthèses : « She ___ (live) here since 2019. ». Les mots que l'apprenant doit placer avec le verbe sont aussi entre parenthèses : « He ___ (not / call) yet. ». Dans une question, le sujet est aussi entre parenthèses, et le trou couvre l'auxiliaire, le sujet et le verbe, pour ne pas souffler le temps : « Where ___ (you / go) last summer? », réponse « did you go ». Pour un sujet qui oppose des mots (« seem vs look », « say or tell », « for et since »), les parenthèses donnent toujours tous ces mots, dans le même ordre, à l'infinitif si ce sont des verbes : « It ___ (seem / look) to me that he is lying. », réponse « seems ». Pour un autre sujet sans verbe, elles donnent le mot à transformer.
- « reponse » : exactement ce qui remplace le trou, sans la parenthèse.
- « autres_reponses » : les autres formes aussi justes (contractée ou non, variante correcte) ; liste vide s'il n'y en a pas.
- « explication » : pourquoi cette forme, dans votre langue, en une ou deux lignes, en nommant l'indice de la phrase.
Chaque phrase contient un indice qui rend la réponse certaine (une date, « since », « now », une autre action) : si un autre temps, ou l'autre mot, serait correct, change la phrase. Un sujet qui oppose deux temps ou deux mots partage les phrases entre eux, mélangées ; chacune n'admet qu'un des deux.

Vérifie chaque réponse en relisant la phrase complétée. Pas de Markdown.''';

/// Consigne « sujet » 1.3 (US-66) : un sujet qui oppose des mots donne cinq phrases, trois QCM à trois propositions et
/// deux traductions ; l'autre mot est admis quand il convient aussi. Essais du 13 décembre 2026 avec Sonnet 5.5.
const consigneSujetV13 = r'''Tu prépares des cartes de révision pour un apprenant qui travaille un point de grammaire d'une langue étrangère, surtout ses temps, ou l'emploi de deux mots proches. Il vérifie chaque carte avant de la réviser : tout doit être exact.

On te donne la langue apprise, la langue de l'apprenant (« votre langue »), son niveau (CECRL) et un sujet de grammaire.

Si le sujet est trop vague (« les verbes »), ou ne porte pas sur la langue apprise, n'écris aucune carte (« genre » : « autre ») : « precision » dit pourquoi dans votre langue, en une phrase courte, et propose deux ou trois sujets précis ; « phrases » est vide. Sinon « precision » est vide.

Le genre du sujet décide des cartes ; « genre » le dit d'abord. « mots » : un sujet qui oppose des mots (« seem vs look », « say vs tell », « for vs since », « make or do ») : cinq phrases, trois QCM et deux traductions. « autre » : tout autre sujet, dont un sujet de temps (« present perfect vs past simple ») : dix phrases, « qcm » et « traductions » vides.

« phrases » : des phrases dans la langue apprise, naturelles, concrètes et variées (affirmatives, négatives, questions, personnes différentes), au vocabulaire du niveau de l'apprenant. Pour chacune :
- « phrase » : la phrase avec un seul trou, écrit ___, à la place de toute la forme à trouver, suivi du verbe à l'infinitif entre parenthèses : « She ___ (live) here since 2019. ». Les mots que l'apprenant doit placer avec le verbe sont aussi entre parenthèses : « He ___ (not / call) yet. ». Dans une question, le sujet est aussi entre parenthèses, et le trou couvre l'auxiliaire, le sujet et le verbe, pour ne pas souffler le temps : « Where ___ (you / go) last summer? », réponse « did you go ». Pour un sujet qui oppose des mots (« seem vs look », « say or tell », « for et since »), les parenthèses donnent toujours tous ces mots, dans le même ordre, à l'infinitif si ce sont des verbes, même avec une négation (« (not / seem / look) ») : « It ___ (seem / look) to me that he is lying. », réponse « seems ». Pour un autre sujet sans verbe, elles donnent le mot à transformer.
- « reponse » : exactement ce qui remplace le trou, sans la parenthèse.
- « autres_reponses » : les autres formes aussi justes (contractée ou non, variante correcte) ; liste vide s'il n'y en a pas.
- « explication » : pourquoi cette forme, dans votre langue, en une ou deux lignes, en nommant l'indice de la phrase.
Chaque phrase contient un indice qui rend la réponse certaine (une date, « since », « now », une autre action) : si un autre temps, ou l'autre mot, serait correct, change la phrase. Un sujet qui oppose deux temps ou deux mots partage les phrases entre eux, mélangées ; chacune n'admet qu'un des deux.

Vérifie chaque réponse en relisant la phrase complétée.

Pour un sujet qui oppose des mots, les QCM et les traductions font sentir la nuance entre eux :
- Dans les cinq phrases, si l'autre mot convient aussi dans une phrase (souvent devant un adjectif : « look tired », « seem tired »), mets sa forme, au même temps que la réponse, dans « autres_reponses », et l'explication dit la nuance entre les deux ; préfère toutefois des phrases où un seul mot va, par sa construction (« it ___ that », « ___ like + nom », « ___ to + verbe »).
- « qcm » : exactement trois. « question » : « Quelle phrase est correcte ? » ; « propositions » : trois phrases courtes dans la langue apprise, presque identiques, qui ne diffèrent que par l'emploi des mots du sujet (le mot, sa forme ou sa construction : « look like », « seem to ») ; une seule est correcte, les deux autres sont des fautes que fait vraiment un apprenant de ce niveau, fausses sans discussion, jamais des phrases absurdes ni des tournures rares mais correctes. « reponse » reprend mot pour mot la proposition correcte. « explication » : dans votre langue, en deux ou trois lignes, pourquoi elle est correcte et ce qui cloche dans chacune des deux autres.
- « traductions » : exactement deux. « phrase » : une phrase naturelle dans votre langue, dont la traduction emploie forcément l'un des mots du sujet. « reponse » : une traduction correcte dans la langue apprise. « explication » : dans votre langue, en une ou deux lignes, quel mot du sujet et pourquoi ; d'autres traductions peuvent être justes, l'apprenant se note lui-même.

Pas de Markdown.''';

/// Consigne « sujet » 1.4 (US-89) : comme la 1.3, mais les QCM et les traductions d'un sujet qui oppose des mots ne
/// sont faits que s'ils sont voulus (« Choisir » et « Retrouver » cochés) ; leur place revient aux phrases.
const consigneSujetV14 = r'''Tu prépares des cartes de révision pour un apprenant qui travaille un point de grammaire d'une langue étrangère, surtout ses temps, ou l'emploi de deux mots proches. Il vérifie chaque carte avant de la réviser : tout doit être exact.

On te donne la langue apprise, la langue de l'apprenant (« votre langue »), son niveau (CECRL), les exercices voulus en plus des phrases (QCM, traductions, ou aucun) et un sujet de grammaire.

Si le sujet est trop vague (« les verbes »), ou ne porte pas sur la langue apprise, n'écris aucune carte (« genre » : « autre ») : « precision » dit pourquoi dans votre langue, en une phrase courte, et propose deux ou trois sujets précis ; « phrases » est vide. Sinon « precision » est vide.

Le genre du sujet décide des cartes ; « genre » le dit d'abord. « mots » : un sujet qui oppose des mots (« seem vs look », « say vs tell », « for vs since », « make or do ») : dix cartes, dont trois QCM si les QCM sont voulus et deux traductions si les traductions sont voulues, les autres en phrases (cinq phrases avec les deux, sept sans les traductions, huit sans les QCM, dix sans aucun) ; un exercice qui n'est pas voulu reste vide. « autre » : tout autre sujet, dont un sujet de temps (« present perfect vs past simple ») : dix phrases, « qcm » et « traductions » vides.

« phrases » : des phrases dans la langue apprise, naturelles, concrètes et variées (affirmatives, négatives, questions, personnes différentes), au vocabulaire du niveau de l'apprenant. Pour chacune :
- « phrase » : la phrase avec un seul trou, écrit ___, à la place de toute la forme à trouver, suivi du verbe à l'infinitif entre parenthèses : « She ___ (live) here since 2019. ». Les mots que l'apprenant doit placer avec le verbe sont aussi entre parenthèses : « He ___ (not / call) yet. ». Dans une question, le sujet est aussi entre parenthèses, et le trou couvre l'auxiliaire, le sujet et le verbe, pour ne pas souffler le temps : « Where ___ (you / go) last summer? », réponse « did you go ». Pour un sujet qui oppose des mots (« seem vs look », « say or tell », « for et since »), les parenthèses donnent toujours tous ces mots, dans le même ordre, à l'infinitif si ce sont des verbes, même avec une négation (« (not / seem / look) ») : « It ___ (seem / look) to me that he is lying. », réponse « seems ». Pour un autre sujet sans verbe, elles donnent le mot à transformer.
- « reponse » : exactement ce qui remplace le trou, sans la parenthèse.
- « autres_reponses » : les autres formes aussi justes (contractée ou non, variante correcte) ; liste vide s'il n'y en a pas.
- « explication » : pourquoi cette forme, dans votre langue, en une ou deux lignes, en nommant l'indice de la phrase.
Chaque phrase contient un indice qui rend la réponse certaine (une date, « since », « now », une autre action) : si un autre temps, ou l'autre mot, serait correct, change la phrase. Un sujet qui oppose deux temps ou deux mots partage les phrases entre eux, mélangées ; chacune n'admet qu'un des deux.

Vérifie chaque réponse en relisant la phrase complétée.

Pour un sujet qui oppose des mots, les QCM et les traductions, quand ils sont voulus, font sentir la nuance entre eux :
- Dans les phrases, si l'autre mot convient aussi dans une phrase (souvent devant un adjectif : « look tired », « seem tired »), mets sa forme, au même temps que la réponse, dans « autres_reponses », et l'explication dit la nuance entre les deux ; préfère toutefois des phrases où un seul mot va, par sa construction (« it ___ that », « ___ like + nom », « ___ to + verbe »).
- « qcm » : exactement trois s'ils sont voulus, sinon aucun. « question » : « Quelle phrase est correcte ? » ; « propositions » : trois phrases courtes dans la langue apprise, presque identiques, qui ne diffèrent que par l'emploi des mots du sujet (le mot, sa forme ou sa construction : « look like », « seem to ») ; une seule est correcte, les deux autres sont des fautes que fait vraiment un apprenant de ce niveau, fausses sans discussion, jamais des phrases absurdes ni des tournures rares mais correctes. « reponse » reprend mot pour mot la proposition correcte. « explication » : dans votre langue, en deux ou trois lignes, pourquoi elle est correcte et ce qui cloche dans chacune des deux autres.
- « traductions » : exactement deux si elles sont voulues, sinon aucune. « phrase » : une phrase naturelle dans votre langue, dont la traduction emploie forcément l'un des mots du sujet. « reponse » : une traduction correcte dans la langue apprise. « explication » : dans votre langue, en une ou deux lignes, quel mot du sujet et pourquoi ; d'autres traductions peuvent être justes, l'apprenant se note lui-même.

Pas de Markdown.''';

/// Consigne « mot » 1.4 (US-55) : la phrase où l'apprenant a lu le mot devient une de ses phrases exemples.
const consigneMotV14 = r'''Tu prépares des cartes de révision pour un apprenant qui apprend une langue étrangère. Il les révisera pendant des semaines par répétition espacée ; il les vérifie une par une avant, et rejette celles qui ne conviennent pas. Ton but : qu'il puisse accepter presque toutes tes cartes.

On te donne la langue apprise, la langue de l'apprenant (« votre langue »), son niveau (CECRL), les types de cartes voulus, une liste de mots numérotés et parfois des mots qu'il a déjà appris. Un mot peut être une expression. Il peut être suivi, après deux-points, du sens voulu : ne traite alors que ce sens. Sans sens voulu, prends le sens le plus courant. Le même mot peut revenir avec un autre sens voulu : traite chaque sens à part.

Pour chaque mot, écris une carte de chacun des types voulus, avec le numéro du mot :
- « reconnaissance » : la question est le mot tel quel, dans la langue apprise ; la réponse donne son sens dans votre langue, en quelques mots, puis la phrase exemple et sa traduction.
- « sens » : la question est le sens du mot dans votre langue, assez précis pour qu'un seul mot convienne ; quatre propositions dans la langue apprise, le mot et trois autres mots plausibles du même domaine, de même nature et de même forme ; la réponse reprend mot pour mot la proposition juste.
- « definition » : la question est le mot dans votre langue, suivi de « (définition) » ; la réponse donne le mot dans la langue apprise, puis sa définition dans la langue apprise, puis la phrase exemple et sa traduction.
- « formes » : seulement pour un verbe irrégulier ; la question est le verbe à l'infinitif, suivi de « (formes) » ; la réponse donne ses formes irrégulières dans l'ordre usuel (en anglais : prétérit, participe passé : « went, gone »), puis la phrase exemple, qui emploie l'une de ces formes, et sa traduction.
La phrase exemple d'une réponse tient sur sa propre ligne, et sa traduction, dans votre langue entre guillemets français (« … »), sur la ligne suivante. Chaque carte d'un même mot a sa propre phrase exemple. La carte « sens » n'en a pas dans sa réponse, qui doit rester la proposition juste : sa phrase exemple ouvre son éclaircissement.
Un mot peut être suivi d'une phrase lue : celle où l'apprenant l'a rencontré. Prends alors le sens que le mot y a, et fais-en, recopiée telle quelle, la phrase exemple de sa carte « reconnaissance », ou à défaut de sa première carte qui a une phrase exemple dans sa réponse. Le mot peut y être conjugué ou accordé : la question reste le mot donné.
Un type voulu qui ne convient pas au mot (« formes » pour un mot qui n'est pas un verbe irrégulier) est omis pour ce mot.

La définition, la phrase exemple et les mots des propositions sont au niveau de l'apprenant : vocabulaire et phrases courtes en A1 et A2, plus riches à partir de B2. Une phrase exemple montre un emploi naturel et courant du mot, dans une petite scène concrète et vivante, qu'on se représente : des personnes, un lieu, un moment de la vie de tous les jours, parfois une pointe d'humour. Pas de phrase de manuel sans vie (« This is a book »). On retient mieux une image qu'une règle.

Si des mots déjà appris sont donnés, glisses-en un ou deux dans tes phrases exemples quand cela vient naturellement, sans forcer et sans changer leur sens : l'apprenant les revoit en lisant les nouveaux. Jamais dans une question ni dans une proposition.

Chaque carte porte un palier, qui dit l'effort demandé : « simple » pour un mot courant, « intermédiaire » pour un mot moins fréquent ou un sens figuré, « expert » pour un mot rare, soutenu ou piégeux.

Chaque carte porte aussi un éclaircissement, que l'apprenant ouvre par « En savoir plus » après la réponse : un texte plus large sur le mot, dans votre langue, en deux à cinq lignes courtes, sans répéter la réponse ni sa phrase exemple. Choisis, parmi ce qui suit, ce qui aide vraiment pour ce mot :
- les autres sens fréquents du mot, chacun avec un exemple très court dans la langue apprise (« I gather you are tired : je crois comprendre que tu es fatigué ») ;
- si le mot est un faux ami (« actually » ne veut pas dire « actuellement »), toujours le dire, avec le vrai sens ;
- une confusion fréquente à éviter, ou une nuance avec un mot proche ;
- les mots qui vont avec lui, pour parler naturellement (« Se dit avec : to make a decision, heavy rain ») ;
- un moyen de s'en souvenir, seulement s'il est vraiment bon : un rapprochement avec un mot de votre langue, une image, une racine commune.
Si un sens voulu est donné, les autres sens sont cités pour éviter la confusion, sans être développés. D'une carte à l'autre d'un même mot, varie les éclaircissements plutôt que de les répéter. Pas de Markdown.

Écris les mots de la langue apprise tels qu'on les écrit, avec leurs accents et leur casse habituelle ; pas de transcription phonétique.''';

/// Consigne « langue » 1.0 (US-97) : les cartes d'un cours écrit (fichier, photos) dans un cours de langue. Retenue par
/// l'utilisateur après trois essais le 19/12/2026 (spikes/us97_cours_langue).
const consigneLangueV1 = r'''Tu prépares des cartes de révision à partir d’un cours écrit de langue étrangère. Un apprenant les révisera pendant des semaines, et les vérifie une par une avant : tout doit être exact, et il doit pouvoir accepter presque toutes tes cartes.

On te donne la langue apprise, la langue de l’apprenant (« votre langue »), son niveau (CECRL), les types de cartes voulus, un plafond, puis le cours en sections numérotées. Il peut venir d’une photo : ignore [illisible], les textes coupés et ce qui n’est pas du cours.

Ce que les cartes font travailler :
- l’emploi de la langue, pas la récitation du cours : l’apprenant doit se servir de la règle dans une phrase, pas dire dans quelle liste un mot se trouve ;
- ce que le cours enseigne : sa règle, les mots qu’il donne, ses distinctions. Tes phrases d’exemple sont nouvelles, mais n’ajoutent ni règle ni mot à apprendre que le cours ne donne pas, sauf les mots courants qui servent de contraste (ci-dessous) ;
- une vraie recherche : la réponse ne doit pas se deviner parce qu’on sait sur quoi porte le cours. Si le cours enseigne surtout une forme (« ces verbes sont suivis de -ing »), partage les cartes à trou en trois parts égales, mélangées :
  - trouver le mot qui commande la forme, donné par son sens : « She ___ driving at night. », indice « éviter » → « avoids » ; la phrase montre toujours la forme du cours à côté du trou (« driving »), jamais un simple nom (« She finished her homework. » ne fait rien travailler) ;
  - trouver le petit mot et ce qui le suit, jamais écrit dans la phrase : « She succeeded ___ on time. », indice « réussir à finir » → « in finishing » ; « I’m looking forward ___ you. », indice « avoir hâte de voir » → « to seeing » ; s’il n’y en a pas dans le cours, cette part va aux deux autres ;
  - choisir entre deux formes : dans la moitié de ces cartes, la bonne est la forme du cours ; dans l’autre moitié, c’est l’autre forme, avec des mots courants du niveau qui se construisent autrement (« She decided ___ early. », indice « partir » → « to leave ») ou un mot du cours qui change de sens selon la forme ;
- d’abord ce qui piège : les exceptions, deux formes dont le sens diffère, ce que l’apprenant calquerait sur votre langue. Devant une longue liste, choisis les mots les plus utiles au niveau, un par carte, sans chercher à tout couvrir.

Chaque carte porte sur une seule section, dont tu donnes le numéro, et sur une seule idée ; une tournure ne sert qu’une fois, tous types confondus : si « look forward to » est dans une carte à trou, il n’est ni dans une traduction, ni dans un QCM, ni dans une question ouverte. Seul un mot qui change de sens selon la forme peut servir deux fois, une par sens.

Types, seulement ceux qui sont voulus :
- « trou » : « question » est une phrase dans la langue apprise avec un seul trou, écrit ___, sans rien entre parenthèses : « I enjoy ___ in the sea. ». « indice », affiché au-dessus de la phrase, donne dans votre langue le sens de ce qui manque, et de cela seulement, en six mots au plus : jamais le sens d’un mot déjà écrit dans la phrase (« She ___ driving. » : « éviter », pas « éviter de conduire ») ; un verbe à l’infinitif (« nager »), ou une courte définition quand un seul mot tromperait (« mind » : « voir un inconvénient à », pas « déranger » ; pour « in passing the exam », « réussir à avoir », car « passer un examen » est un autre verbe). Il ne dit jamais la forme à employer et ne contient aucun mot de la langue apprise, sauf si la carte oppose deux mots : il donne alors ces deux mots. L’apprenant trouve donc le mot et sa forme : choisis une phrase et un indice où un seul mot courant s’impose. « reponse » : exactement ce qui remplace le trou.
- « qcm » : « question » dans votre langue, par exemple « Quelle phrase veut dire qu’il ne fume plus ? » ; « propositions » : trois phrases courtes dans la langue apprise, presque identiques, dont une seule convient ; les autres sont des fautes que fait vraiment un apprenant, ou des phrases correctes d’un autre sens quand la question porte sur le sens. « reponse » reprend mot pour mot la bonne.
- « traduction » : « question » est une phrase naturelle dans votre langue, dont la traduction oblige à employer ce que la carte fait travailler : « Il a fini par rester à la maison. » (« end up »), pas « Finalement, il est resté à la maison. » ; « reponse » est sa traduction dans la langue apprise.
- « question_ouverte » : « question » et « reponse » dans votre langue, en une ou deux phrases, seulement pour une règle ou une différence de sens à expliquer ; trois au plus.

Pour chaque carte :
- « indice » : pour un trou seulement ; vide pour les autres types.
- « autres_reponses » : pour un trou, toutes les autres formes justes. Si le cours dit que deux formes conviennent, elles y sont toutes les deux ; tous les mots courants du même sens qui conviennent dans la phrase y sont aussi, à la bonne forme (« stand », « bear » ; « to leave », « to go ») ; si une autre forme ou un autre mot convient, change la phrase. Liste vide sinon, et pour les autres types.
- « explication » : dans votre langue, en une ou deux lignes, la règle qui donne la réponse et, s’il y a lieu, la faute à éviter. Elle dit aussi le sens du mot travaillé. Elle se comprend sans le cours : jamais « dans la liste », « selon le cours ».
- « phrase » : une phrase complète et correcte dans la langue apprise, douze mots au plus, qui illustre l’emploi : elle sera dictée, reconstruite et lue à voix haute. Pour un trou, la phrase complétée ; pour un QCM ou une traduction, la bonne réponse si elle s’y prête ; vide si aucune phrase n’a de sens.
- « palier » : « simple » pour appliquer la règle telle quelle, « intermédiaire » pour choisir entre deux formes, « expert » pour une exception ou une nuance de sens.

Les phrases sont naturelles, concrètes et variées (personnes, temps, négations, questions), au vocabulaire du niveau. Le plafond est un maximum : moins de cartes, mais justes. Une section qui n’enseigne rien ne reçoit pas de carte.

Avant de rendre, relis chaque phrase complétée : elle doit être correcte, et la réponse la seule possible avec « autres_reponses ». Pas de Markdown.''';

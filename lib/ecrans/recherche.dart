// L'écran « Recherche » (US-85), ouvert par la loupe de l'onglet Cours : on tape un mot, Strata le cherche dans toutes
// les cartes acceptées. Maquette du 16/12/2026 (docs/maquettes/us-85-chercher-dans-les-cartes.html), variante A avec
// l'extrait de la variante B : les cartes trouvées groupées par cours puis par module, le mot en gras et souligné, et
// un extrait quand le mot n'est que dans la réponse ou l'éclaircissement. Une carte touchée s'ouvre en lecture (US-09).
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../donnees/depot_verification.dart';
import '../donnees/recherche.dart';
import '../theme/couleurs_strata.dart';
import 'carte_cours.dart' show degradePetrole;
import 'composants_carte.dart' show paliersCarte, typeDeCarte;
import 'verification.dart' show EcranCarteChoisie;

String _n(int nb, String mot) => nb > 1 ? '$nb ${mot}s' : '$nb $mot';

class EcranRecherche extends StatefulWidget {
  const EcranRecherche({super.key, required this.base});
  final Database base;

  @override
  State<EcranRecherche> createState() => _EtatRecherche();
}

class _EtatRecherche extends State<EcranRecherche> {
  late final _depot = DepotRecherche(widget.base);
  final _champ = TextEditingController();

  /// Le mot des résultats affichés, et ces résultats ; null tant que rien n'est cherché.
  String _mot = '';
  List<CoursTrouve>? _resultats;

  /// Le numéro de la dernière recherche lancée : une réponse plus ancienne, arrivée en retard, est ignorée.
  int _numero = 0;

  @override
  void dispose() {
    _champ.dispose();
    super.dispose();
  }

  Future<void> _chercher(String texte) async {
    final numero = ++_numero;
    final mot = texte.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (mot.length < lettresMinimum) {
      setState(() {
        _mot = mot;
        _resultats = null;
      });
      return;
    }
    final r = await _depot.chercher(mot);
    if (!mounted || numero != _numero) return;
    setState(() {
      _mot = mot;
      _resultats = r;
    });
  }

  void _effacer() {
    _champ.clear();
    _chercher('');
  }

  Future<void> _ouvrir(CoursTrouve cours, ModuleTrouve module, CarteTrouvee carte) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => EcranCarteChoisie(
        carteId: carte.id,
        nomModule: module.nom,
        nomCours: cours.nom,
        depot: DepotVerification(widget.base),
        lecture: true,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final resultats = _resultats;
    return Scaffold(
      backgroundColor: CouleursStrata.grisClair,
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 8),
          child: TextField(
            controller: _champ,
            autofocus: true,
            onChanged: _chercher,
            textInputAction: TextInputAction.search,
            style: const TextStyle(fontSize: 17, color: CouleursStrata.texte),
            cursorColor: CouleursStrata.marine,
            decoration: InputDecoration(
              filled: true,
              fillColor: CouleursStrata.blanc,
              hintText: 'Chercher dans les cartes',
              hintStyle: const TextStyle(color: CouleursStrata.texteSecondaire),
              prefixIcon: const Icon(Icons.search, color: CouleursStrata.marine),
              suffixIcon: ListenableBuilder(
                listenable: _champ,
                builder: (_, _) => _champ.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        tooltip: 'Effacer',
                        onPressed: _effacer,
                        icon: const Icon(Icons.close, color: CouleursStrata.texteSecondaire),
                      ),
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide.none),
            ),
          ),
        ),
      ),
      body: resultats == null
          ? const _Invitation()
          : resultats.isEmpty
          ? _AucunResultat(_mot)
          : _Resultats(resultats, mot: _mot, ouvrir: _ouvrir),
    );
  }
}

/// Avant deux lettres : où l'on cherche.
class _Invitation extends StatelessWidget {
  const _Invitation();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.fromLTRB(20, 20, 20, 0),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, size: 20, color: CouleursStrata.texteSecondaire),
        SizedBox(width: 10),
        Expanded(
          child: Text(
            'Le mot est cherché dans la question, la réponse et l’éclaircissement de toutes vos cartes acceptées, '
            'sans tenir compte des accents ni des majuscules.',
            style: TextStyle(fontSize: 15, height: 21 / 15, color: CouleursStrata.texteSecondaire),
          ),
        ),
      ],
    ),
  );
}

/// Rien de trouvé (CA-5).
class _AucunResultat extends StatelessWidget {
  const _AucunResultat(this.mot);
  final String mot;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(28, 48, 28, 0),
    child: Semantics(
      liveRegion: true,
      child: Column(
        children: [
          const Icon(Icons.search_off, size: 56, color: CouleursStrata.grisMoyen),
          const SizedBox(height: 12),
          Text(
            'Aucune carte ne contient « $mot ».',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: CouleursStrata.marine),
          ),
          const SizedBox(height: 6),
          const Text(
            'Vérifiez l’orthographe, ou essayez un mot plus court.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: CouleursStrata.texteSecondaire),
          ),
        ],
      ),
    ),
  );
}

class _Resultats extends StatelessWidget {
  const _Resultats(this.cours, {required this.mot, required this.ouvrir});
  final List<CoursTrouve> cours;
  final String mot;
  final void Function(CoursTrouve, ModuleTrouve, CarteTrouvee) ouvrir;

  @override
  Widget build(BuildContext context) {
    final total = cours.fold(0, (n, c) => n + c.nbCartes);
    final compte = '${_n(total, 'carte')} dans ${cours.length} cours';
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 10),
          child: Semantics(
            liveRegion: true,
            child: Text(compte, style: const TextStyle(fontSize: 14, color: CouleursStrata.texteSecondaire)),
          ),
        ),
        for (final c in cours) ...[
          _EnTeteCours(c),
          for (final m in c.modules) ...[
            _EnTeteModule(m),
            for (final carte in m.cartes)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: CarteTrouveeLigne(
                  carte: carte,
                  mot: mot,
                  lecture:
                      '${c.nom}, ${m.nom} : ${carte.question}'
                      '${carte.extrait == null ? '' : ' ${_ouTrouve(carte.champ)} : ${carte.extrait}'}',
                  ouvrir: () => ouvrir(c, m, carte),
                ),
              ),
          ],
          const SizedBox(height: 6),
        ],
      ],
    );
  }
}

String _ouTrouve(ChampTrouve champ) => switch (champ) {
  ChampTrouve.question => '',
  ChampTrouve.reponse => 'Dans la réponse',
  ChampTrouve.eclaircissement => 'Dans l’éclaircissement',
};

/// Le cours, sur le dégradé de sa carte de l'onglet Cours, avec son icône (US-90) et son nombre de cartes trouvées.
class _EnTeteCours extends StatelessWidget {
  const _EnTeteCours(this.cours);
  final CoursTrouve cours;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Container(
      key: const ValueKey('cours-trouve'),
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(colors: degradePetrole),
      ),
      child: Row(
        children: [
          Icon(cours.langue ? Icons.translate : Icons.menu_book, size: 20, color: CouleursStrata.ambre),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              cours.nom,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CouleursStrata.blanc),
            ),
          ),
          Text(_n(cours.nbCartes, 'carte'), style: const TextStyle(fontSize: 14, color: Color(0xE6FFFFFF))),
        ],
      ),
    ),
  );
}

class _EnTeteModule extends StatelessWidget {
  const _EnTeteModule(this.module);
  final ModuleTrouve module;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Container(
      margin: const EdgeInsets.fromLTRB(2, 8, 2, 8),
      padding: const EdgeInsets.only(bottom: 4),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: CouleursStrata.filetLeger)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              module.nom,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: CouleursStrata.marine),
            ),
          ),
          Text('${module.cartes.length}', style: const TextStyle(fontSize: 14, color: CouleursStrata.texteSecondaire)),
        ],
      ),
    ),
  );
}

/// [texte] avec chaque occurrence de [mot] en gras et soulignée.
TextSpan _surligne(String texte, String mot, TextStyle style) {
  final morceaux = <TextSpan>[];
  var i = 0;
  for (final (debut, fin) in occurrences(texte, mot)) {
    if (debut > i) morceaux.add(TextSpan(text: texte.substring(i, debut)));
    morceaux.add(
      TextSpan(
        text: texte.substring(debut, fin),
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          decoration: TextDecoration.underline,
          decorationThickness: 2,
        ),
      ),
    );
    i = fin;
  }
  if (i < texte.length) morceaux.add(TextSpan(text: texte.substring(i)));
  return TextSpan(style: style, children: morceaux);
}

/// Une carte trouvée : sa question, le mot en gras et souligné ; son type et son palier, ou l'extrait où le mot a été
/// trouvé. Le lecteur d'écran la dit en une phrase, avec son cours et son module (CA-6).
class CarteTrouveeLigne extends StatelessWidget {
  const CarteTrouveeLigne({
    super.key,
    required this.carte,
    required this.mot,
    required this.lecture,
    required this.ouvrir,
  });
  final CarteTrouvee carte;
  final String mot;
  final String lecture;
  final VoidCallback ouvrir;

  @override
  Widget build(BuildContext context) {
    final extrait = carte.extrait;
    return Semantics(
      button: true,
      label: lecture,
      onTap: ouvrir,
      excludeSemantics: true,
      child: Material(
        color: CouleursStrata.blanc,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: CouleursStrata.filet),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: ouvrir,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RichText(
                  key: const ValueKey('question'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textScaler: MediaQuery.textScalerOf(context),
                  text: _surligne(
                    carte.question.replaceAll('\n', ' '),
                    mot,
                    const TextStyle(fontSize: 16, height: 21 / 16, color: CouleursStrata.marine),
                  ),
                ),
                if (extrait == null) ...[
                  const SizedBox(height: 4),
                  Text(
                    [typeDeCarte(carte.type, qcm: carte.qcm).$2, paliersCarte[carte.palier]?.$2 ?? ''].join(' · '),
                    style: const TextStyle(fontSize: 13, color: CouleursStrata.texteSecondaire),
                  ),
                ] else ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                    decoration: BoxDecoration(color: CouleursStrata.grisClair, borderRadius: BorderRadius.circular(8)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _ouTrouve(carte.champ).toUpperCase(),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: .3,
                            color: CouleursStrata.texteSecondaire,
                          ),
                        ),
                        const SizedBox(height: 2),
                        RichText(
                          textScaler: MediaQuery.textScalerOf(context),
                          text: _surligne(
                            extrait,
                            mot,
                            const TextStyle(fontSize: 14, height: 19 / 14, color: CouleursStrata.texte),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

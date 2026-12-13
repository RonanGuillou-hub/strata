// Le volet « Signaler un problème » (US-41) : l'aperçu de la capture, « Joindre la capture », puis « Envoyer ».
import 'package:material_ui/material_ui.dart';

import '../donnees/signalement.dart';
import '../theme/couleurs_strata.dart';
import 'notification.dart';
import 'volet.dart';

/// Ouvre le volet du signalement (CA-1, CA-2) ; rien sans service de signalement (CA-5).
Future<void> ouvrirSignalement(BuildContext context) async {
  final signalement = PorteSignalement.de(context);
  if (signalement == null) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => VoletSignalement(signalement: signalement),
  );
}

/// Le drapeau de la barre du haut, à droite de chaque écran (CA-1) : il capture l'écran affiché, puis ouvre le volet
/// (CA-3). Rien sans adresse fixée à la construction (CA-5). Icône seule, comme la maison : la barre n'a pas la place
/// d'un libellé.
class BoutonSignaler extends StatelessWidget {
  const BoutonSignaler({super.key, this.couleur, this.avant, this.apres});

  /// La couleur de l'icône : celle de la barre du haut, ou du blanc sur le bandeau marine de la séance (US-72 CA-1).
  final Color? couleur;

  /// Appelés à l'ouverture et à la fermeture du volet : la séance n'y compte pas le temps passé (US-72 CA-3).
  final VoidCallback? avant;
  final VoidCallback? apres;

  @override
  Widget build(BuildContext context) {
    final signalement = PorteSignalement.de(context);
    if (signalement == null) return const SizedBox.shrink();
    return IconButton(
      key: const ValueKey('signaler'),
      tooltip: 'Signaler',
      icon: Icon(Icons.flag_outlined, color: couleur),
      onPressed: () async {
        avant?.call();
        await signalement.prendre();
        if (context.mounted) await ouvrirSignalement(context);
        apres?.call();
      },
    );
  }
}

class VoletSignalement extends StatefulWidget {
  const VoletSignalement({super.key, required this.signalement});
  final Signalement signalement;

  @override
  State<VoletSignalement> createState() => _EtatVoletSignalement();
}

class _EtatVoletSignalement extends State<VoletSignalement> {
  late var _joindre = widget.signalement.capture != null;
  var _enCours = false;

  Future<void> _envoyer() async {
    setState(() => _enCours = true);
    try {
      await widget.signalement.envoyer(joindre: _joindre);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      debugPrint('US-41 envoi : $e');
      if (!mounted) return;
      setState(() => _enCours = false);
      // Pas de « Signaler » sur ce message-ci : un avertissement, pas une erreur de l'application.
      signaler(
        context,
        'Aucune application de messagerie n’a pu s’ouvrir. Installez-en une (Gmail, Outlook), puis réessayez.',
        nature: NatureNotification.avertissement,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.signalement;
    final textes = Theme.of(context).textTheme;
    final capture = s.capture;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TeteVolet('Signaler un problème'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Votre messagerie s’ouvre avec un message prêt : décrivez ce qui s’est passé, puis envoyez-le. '
                    'Il dit la version de Strata, le service d’IA et le téléphone, jamais votre clé d’accès.',
                    style: textes.bodyMedium?.copyWith(color: CouleursStrata.texte),
                  ),
                  if (capture != null) ...[
                    const SizedBox(height: 12),
                    // L'aperçu, pour voir ce qui partirait : la capture peut montrer le contenu d'un cours (CA-3).
                    Semantics(
                      label: 'Capture de l’écran ${s.ecranCapture}, ${_joindre ? 'jointe' : 'non jointe'}',
                      image: true,
                      excludeSemantics: true,
                      child: Center(
                        child: Opacity(
                          opacity: _joindre ? 1 : .35,
                          child: Container(
                            key: const ValueKey('apercu-capture'),
                            constraints: const BoxConstraints(maxHeight: 220),
                            decoration: BoxDecoration(
                              border: Border.all(color: CouleursStrata.marine.withValues(alpha: .3)),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Image.memory(capture, fit: BoxFit.contain),
                          ),
                        ),
                      ),
                    ),
                    CheckboxListTile(
                      key: const ValueKey('joindre-capture'),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _joindre,
                      onChanged: (v) => setState(() => _joindre = v ?? false),
                      title: const Text('Joindre la capture'),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: _enCours ? null : _envoyer,
                      icon: const Icon(Icons.send_outlined),
                      label: const Text('Envoyer'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

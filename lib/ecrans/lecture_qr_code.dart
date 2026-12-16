import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../theme/couleurs_strata.dart';

/// Lit un QR code avec l'appareil photo et rend son texte, ou null si l'apprenant ferme sans rien lire ; lève
/// [AppareilPhotoRefuse] si Strata n'a pas accès à l'appareil photo (US-83). Doublure dans les tests.
typedef LireQrCode = Future<String?> Function(BuildContext contexte);

/// L'accès à l'appareil photo est refusé (US-83 CA-3).
class AppareilPhotoRefuse implements Exception {
  const AppareilPhotoRefuse();
}

/// La lecture par l'appareil photo : ML Kit de Google, sur le téléphone, sans internet (paquet mobile_scanner).
Future<String?> lireQrCodeAvecAppareil(BuildContext contexte) async {
  final lu = await Navigator.of(contexte).push<Object>(MaterialPageRoute(builder: (_) => const _EcranLecture()));
  if (lu is AppareilPhotoRefuse) throw lu;
  return lu as String?;
}

class _EcranLecture extends StatefulWidget {
  const _EcranLecture();

  @override
  State<_EcranLecture> createState() => _EtatLecture();
}

class _EtatLecture extends State<_EcranLecture> {
  final _controleur = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  var _fini = false;

  @override
  void dispose() {
    _controleur.dispose();
    super.dispose();
  }

  /// Un seul retour, même si plusieurs images lisent le code.
  void _rendre(Object resultat) {
    if (_fini) return;
    _fini = true;
    Navigator.of(context).pop(resultat);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(title: const Text('Scanner la clé')),
    body: Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          controller: _controleur,
          onDetect: (capture) {
            for (final code in capture.barcodes) {
              if (code.rawValue case final texte? when texte.isNotEmpty) return _rendre(texte);
            }
          },
          errorBuilder: (contexte, erreur) {
            if (erreur.errorCode == MobileScannerErrorCode.permissionDenied) {
              WidgetsBinding.instance.addPostFrameCallback((_) => _rendre(const AppareilPhotoRefuse()));
            }
            return const SizedBox.shrink();
          },
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            child: Container(
              margin: const EdgeInsets.all(24),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: Text(
                'Visez le QR code de votre clé.',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: CouleursStrata.marine),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

// Spike T-06 (jetable) : choisir un PDF ou un notebook dans OneDrive par le sélecteur de fichiers d'Android,
// puis lire son contenu (pages et caractères d'un PDF avec syncfusion_flutter_pdf, cellules d'un notebook).
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

void main() => runApp(const MaterialApp(title: 'Spike T-06', home: EcranSpike()));

class EcranSpike extends StatefulWidget {
  const EcranSpike({super.key});

  @override
  State<EcranSpike> createState() => _EcranSpikeState();
}

class _EcranSpikeState extends State<EcranSpike> {
  final _journal = <String>[];

  void _noter(String ligne) => setState(() => _journal.insert(0, ligne));

  Future<void> _choisir({required bool filtre}) async {
    final mode = filtre ? 'filtre pdf+ipynb' : 'sans filtre';
    try {
      final fichier = await FilePicker.pickFile(
        type: filtre ? FileType.custom : FileType.any,
        allowedExtensions: filtre ? ['pdf', 'ipynb'] : null,
      );
      if (fichier == null) {
        _noter('[$mode] choix annulé');
        return;
      }
      final chrono = Stopwatch()..start();
      final octets = await fichier.readAsBytes();
      final lecture = chrono.elapsedMilliseconds;
      final ext = fichier.extension?.toLowerCase();
      final buffer = StringBuffer('[$mode] ${fichier.name}\n'
          '  ${octets.length} octets lus en $lecture ms\n'
          '  adresse : ${fichier.uri.scheme}://${fichier.uri.host}\n');
      if (ext == 'pdf') {
        final doc = PdfDocument(inputBytes: octets);
        final texte = PdfTextExtractor(doc).extractText();
        final pages = doc.pages.count;
        doc.dispose();
        final caracteres = texte.replaceAll(RegExp(r'\s'), '').length;
        final debut = texte.trim().replaceAll(RegExp(r'\s+'), ' ');
        buffer.write('  PDF : $pages pages, $caracteres caractères'
            '${caracteres < 50 * pages ? ' → pas de texte exploitable' : ''}\n'
            '  début : « ${debut.substring(0, debut.length.clamp(0, 60))} »');
      } else if (ext == 'ipynb') {
        final cellules = (jsonDecode(utf8.decode(octets)) as Map<String, dynamic>)['cells'] as List;
        final titres = cellules
            .where((c) => c['cell_type'] == 'markdown')
            .expand((c) => (c['source'] is List ? (c['source'] as List).join() : c['source'] as String).split('\n'))
            .where((l) => l.startsWith('#'))
            .length;
        buffer.write('  notebook : ${cellules.length} cellules, $titres titres');
      } else {
        buffer.write('  format refusé : seuls les PDF et les notebooks sont acceptés');
      }
      buffer.write('\n  total : ${chrono.elapsedMilliseconds} ms');
      _noter(buffer.toString());
    } catch (e) {
      _noter('[$mode] erreur : $e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Spike T-06 : OneDrive')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            FilledButton(
                onPressed: () => _choisir(filtre: true), child: const Text('Choisir (filtre PDF et notebook)')),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: () => _choisir(filtre: false), child: const Text('Choisir (sans filtre)')),
            const SizedBox(height: 16),
            Expanded(
              child: ListView(children: [
                for (final l in _journal)
                  Padding(padding: const EdgeInsets.only(bottom: 12), child: SelectableText(l)),
              ]),
            ),
          ]),
        ),
      );
}

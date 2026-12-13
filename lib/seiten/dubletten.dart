// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../personen.dart';
import 'zusammenfuehren.dart';

/// Moegliche Dubletten (Vorschlaege der API nach Name und E-Mail, hoechstens
/// 200, nur im Bereich der angemeldeten Person). Antippen zeigt die Vorschau
/// und fuehrt – nach Rueckfrage – zusammen.
class DublettenSeite extends StatefulWidget {
  const DublettenSeite({super.key, required this.api, required this.rechte});
  final PersonenApi api;
  final RosenwegRechte rechte;

  @override
  State<DublettenSeite> createState() => _DublettenSeiteState();
}

class _DublettenSeiteState extends State<DublettenSeite> {
  late final _liste = ListenSteuerung<Dublette>.lokal(
    alle: widget.api.dubletten,
    suchText: (d) => d.personen.map((p) => '${p.name} ${p.email ?? ''}').join(' '),
    schluessel: (d) => '${d.art}|${d.schluessel}',
    filter: [
      ListenFilter(id: 'exakt', titel: 'Gleicher Name', passt: (d) => d.art == 'exakt' || d.art == 'token'),
      ListenFilter(id: 'email', titel: 'Gleiche E-Mail', passt: (d) => d.art == 'email'),
    ],
  );

  @override
  void dispose() {
    _liste.dispose();
    super.dispose();
  }

  Future<void> _oeffnen(Dublette d) async {
    final fertig = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ZusammenfuehrenSeite(api: widget.api, rechte: widget.rechte, personen: d.personen),
    ));
    if (fertig == true) await _liste.neuLaden();
  }

  @override
  Widget build(BuildContext context) => RosenwegListe<Dublette>(
        steuerung: _liste,
        suchHinweis: 'Name oder E-Mail',
        leerText: 'Keine möglichen Dubletten gefunden.',
        leerSymbol: Icons.check_circle_outline,
        antippen: (d) {
          if (d.personen.length >= 2) _oeffnen(d);
        },
        kopf: const Hinweis(
          'Gleiche E-Mail mit anderem Namen sind oft Familienmitglieder. Nur zusammenführen, wenn es dieselbe Person ist.',
        ),
        spalten: [
          ListenSpalte(id: 'art', titel: 'Grund', text: (d) => d.artText, flex: 2),
          ListenSpalte(id: 'personen', titel: 'Personen', text: (d) => d.personen.map((p) => p.name).join('  ·  '), flex: 4),
          ListenSpalte(id: 'mail', titel: 'E-Mail', text: (d) => d.personen.map((p) => p.email).whereType<String>().toSet().join(', '), flex: 3),
        ],
        kachel: (_, d) => ListTile(
          leading: const Icon(Icons.merge_type),
          title: Text(d.personen.map((p) => p.name).join('  ·  ')),
          subtitle: Text([d.artText, d.personen.map((p) => p.email).whereType<String>().toSet().join(', ')].where((s) => s.isNotEmpty).join('\n')),
          isThreeLine: true,
        ),
      );
}

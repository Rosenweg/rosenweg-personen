// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../personen.dart';

/// Zwei oder mehr Personen zu einer zusammenfuehren – immer mit Vorschau
/// („wo wird die Person verwendet?“, GET /api/personen/:id/verwendung) und
/// Rueckfrage. Die API protokolliert jedes Zusammenfuehren; mit der Karte
/// angemeldet bestaetigt die Person es zusaetzlich per E-Mail.
///
/// Dürfen: Technik/Praesident alles; Ausschuss und Verwaltung Personen ihrer
/// STWEG, ausser sie haben ein eigenes Konto oder wohnen auch in einer
/// anderen STWEG (dann sagt die Vorschau „nur die Technik“).
class ZusammenfuehrenSeite extends StatefulWidget {
  const ZusammenfuehrenSeite({super.key, required this.api, required this.rechte, required this.personen}) : assert(personen.length >= 2);
  final PersonenApi api;
  final RosenwegRechte rechte;
  final List<Person> personen;

  @override
  State<ZusammenfuehrenSeite> createState() => _ZusammenfuehrenSeiteState();
}

class _ZusammenfuehrenSeiteState extends State<ZusammenfuehrenSeite> {
  late int _bleibt = _vorschlag();
  final _verwendung = <int, Verwendung>{};
  final _fehler = <int, String>{};
  bool _laedt = true;
  bool _arbeitet = false;

  /// Vorschlag: die Person mit den meisten Wohnungen, sonst die aelteste.
  int _vorschlag() {
    final l = [...widget.personen]..sort((a, b) {
        final c = b.bezuege.length.compareTo(a.bezuege.length);
        return c != 0 ? c : a.id.compareTo(b.id);
      });
    return l.first.id;
  }

  @override
  void initState() {
    super.initState();
    _vorschauLaden();
  }

  Future<void> _vorschauLaden() async {
    await Future.wait([
      for (final p in widget.personen)
        () async {
          try {
            _verwendung[p.id] = await widget.api.verwendung(p.id);
          } catch (e) {
            _fehler[p.id] = fehlerText(e);
          }
        }(),
    ]);
    if (mounted) setState(() => _laedt = false);
  }

  Person get _person => widget.personen.firstWhere((p) => p.id == _bleibt);
  List<Person> get _weg => [for (final p in widget.personen) if (p.id != _bleibt) p];

  bool get _geschuetzt => widget.personen.any((p) => _verwendung[p.id]?.geschuetzt == true);
  bool get _unklar => widget.personen.any((p) => _fehler.containsKey(p.id));

  Future<void> _ausfuehren() async {
    final weg = _weg;
    final ok = await frage(
      context,
      'Zusammenführen?',
      '${weg.map((p) => p.name).join(', ')} wird gelöscht. Alles, was daran hängt, gehört danach zu ${_person.name}. '
      'Das lässt sich nicht rückgängig machen.',
      ja: 'Zusammenführen',
      gefaehrlich: true,
    );
    if (!ok || !mounted) return;
    setState(() => _arbeitet = true);
    try {
      for (final p in weg) {
        await widget.api.zusammenfuehren(bleibt: _bleibt, weg: p.id);
      }
      if (!mounted) return;
      zeigeMeldung(context, 'Zusammengeführt: ${_person.name}.');
      Navigator.of(context).pop(true);
    } on BestaetigungPerEmail catch (e) {
      // mit der Karte: nichts ist passiert, die Mail wartet auf die Person
      if (mounted) setState(() => _arbeitet = false);
      if (mounted) await zeigeEmailBestaetigung(context, e);
    } catch (e) {
      if (mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    } finally {
      if (mounted && _arbeitet) setState(() => _arbeitet = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Personen zusammenführen')),
      body: RosenwegInhalt(
        child: _laedt
            ? const LadeAnzeige(text: 'Vorschau wird geladen …')
            : ListView(padding: const EdgeInsets.all(16), children: [
                const Hinweis(
                  'Eine Person bleibt, die andere wird gelöscht. Ihre Wohnungen, Vollmachten, Reklamationen und Rufgruppen '
                  'wandern zur bleibenden Person; leere Felder werden aufgefüllt. Das lässt sich nicht rückgängig machen.',
                  art: HinweisArt.warnung,
                ),
                const SizedBox(height: 16),
                Text('Diese Person bleibt', style: t.titleMedium),
                RadioGroup<int>(
                  groupValue: _bleibt,
                  onChanged: (v) => setState(() => _bleibt = v ?? _bleibt),
                  child: Column(children: [
                    for (final p in widget.personen)
                      RadioListTile<int>(
                        value: p.id,
                        title: Text(p.name),
                        subtitle: Text([p.kontakt, p.stwegText].where((s) => s.isNotEmpty).join('\n')),
                        isThreeLine: p.kontakt.isNotEmpty,
                      ),
                  ]),
                ),
                const SizedBox(height: 8),
                for (final p in _weg) _Vorschau(bleibt: _person, weg: p, verwendung: _verwendung[p.id], fehler: _fehler[p.id]),
                if (_geschuetzt)
                  const Hinweis(
                    'Mindestens eine dieser Personen hat ein eigenes Konto oder wohnt auch in einer anderen STWEG. '
                    'Das Zusammenführen macht die Technik.',
                    art: HinweisArt.fehler,
                  ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _arbeitet || _geschuetzt || _unklar ? null : _ausfuehren,
                  icon: _arbeitet
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.merge_type),
                  label: Text('Zusammenführen zu ${_person.name}'),
                ),
              ]),
      ),
    );
  }
}

/// Was beim Zusammenfuehren mit [weg] passiert.
class _Vorschau extends StatelessWidget {
  const _Vorschau({required this.bleibt, required this.weg, this.verwendung, this.fehler});
  final Person bleibt, weg;
  final Verwendung? verwendung;
  final String? fehler;

  @override
  Widget build(BuildContext context) {
    final v = verwendung;
    final felder = bleibt.uebernimmtVon(weg);
    return Abschnitt(
      titel: '${weg.name} geht',
      symbol: Icons.person_remove_outlined,
      kind: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (fehler != null) ListTile(leading: const Icon(Icons.error_outline), title: Text(fehler!)),
        if (v != null) ...[
          ListTile(
            dense: true,
            title: Text(felder.isEmpty ? 'Es werden keine Felder übernommen.' : 'Übernommen in ${bleibt.name}: ${felder.join(', ')}'),
          ),
          ListTile(
            dense: true,
            title: Text(v.wohnungen.isEmpty ? 'Keine Wohnung.' : 'Wohnungen wandern mit:'),
            subtitle: v.wohnungen.isEmpty ? null : Text(v.wohnungen.map((w) => w.text).join('\n')),
          ),
          for (final e in v.verweise.entries) ListTile(dense: true, leading: const Icon(Icons.link, size: 18), title: Text('${e.value} × ${e.key}')),
          if (v.verweise.isEmpty && v.wohnungen.isEmpty) const ListTile(dense: true, title: Text('Sonst hängt nichts an dieser Person.')),
          if (v.hatKonto) const ListTile(dense: true, leading: Icon(Icons.badge_outlined, size: 18), title: Text('Hat ein eigenes Konto.')),
        ],
      ]),
    );
  }
}

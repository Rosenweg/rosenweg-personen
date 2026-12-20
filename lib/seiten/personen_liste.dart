// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../befugnis.dart';
import '../personen.dart';
import 'person.dart';

/// Liste aller Personen, die die angemeldete Person sehen darf (die API
/// beschraenkt auf die eigene STWEG). Suche nach Name, E-Mail und Nummer;
/// Filter „zu pruefen“ und „ohne Wohnung“.
class PersonenSeite extends StatefulWidget {
  const PersonenSeite({super.key, required this.api, required this.rechte});
  final PersonenApi api;
  final RosenwegRechte rechte;

  @override
  State<PersonenSeite> createState() => _PersonenSeiteState();
}

class _PersonenSeiteState extends State<PersonenSeite> {
  bool _notiz = false;
  List<Person> _alle = const [];

  late final _liste = ListenSteuerung<Person>.lokal(
    alle: () async {
      final l = await widget.api.personen();
      _notiz = l.notizSichtbar;
      _alle = l.personen;
      return l.personen;
    },
    suchText: (p) => '${p.name} ${p.email ?? ''} ${p.telefon ?? ''} ${p.mobile ?? ''} ${p.adresse ?? ''}',
    schluessel: (p) => p.id,
    sortierung: const ListenSortierung('name'),
    filter: [
      ListenFilter(id: 'pruefen', titel: 'Zu prüfen', passt: (p) => p.zuPruefen),
      ListenFilter(id: 'ohne', titel: 'Ohne Wohnung', passt: (p) => p.bezuege.isEmpty),
    ],
    sortierer: {'name': (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())},
  );

  @override
  void dispose() {
    _liste.dispose();
    super.dispose();
  }

  Future<void> _oeffnen([Person? p]) async {
    final geaendert = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => PersonSeite(api: widget.api, rechte: widget.rechte, person: p, notizSichtbar: _notiz, alle: _alle),
    ));
    if (geaendert == true) await _liste.neuLaden();
  }

  /// CSV der gerade sichtbaren Personen. Erst ins Protokoll (die API prueft,
  /// ob die Person exportieren darf), dann die Datei.
  Future<void> _exportieren() async {
    final sichtbar = _liste.eintraege;
    if (sichtbar.isEmpty) return;
    try {
      await widget.api.exportProtokollieren(sichtbar.length);
    } on BestaetigungPerEmail catch (e) {
      if (mounted) await zeigeEmailBestaetigung(context, e);
      return;
    } catch (e) {
      if (mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
      return;
    }
    if (!mounted) return;
    await dateiSpeichern(context, DateiDaten(name: 'personen.csv', bytes: utf8.encode(personenCsv(sichtbar)), typ: 'text/csv'));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: RosenwegListe<Person>(
          steuerung: _liste,
          suchHinweis: 'Name, E-Mail oder Nummer',
          leerText: 'Noch keine Personen.',
          leerSymbol: Icons.people_outline,
          antippen: _oeffnen,
          kopf: widget.rechte.exportErlaubt
              ? Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _exportieren,
                    icon: const Icon(Icons.download_outlined),
                    label: const Text('Liste exportieren (CSV)'),
                  ),
                )
              : null,
          spalten: [
            ListenSpalte(id: 'name', titel: 'Name', text: (p) => p.name, flex: 3, sortierbar: true),
            ListenSpalte(id: 'email', titel: 'E-Mail', text: (p) => p.email ?? '', flex: 3),
            ListenSpalte(id: 'tel', titel: 'Telefon', text: (p) => p.mobile ?? p.telefon ?? '', flex: 2),
            ListenSpalte(id: 'wohnung', titel: 'Wohnungen', text: (p) => p.bezuege.isEmpty ? '–' : p.bezuege.map((b) => '${b.stweg}: ${b.wohnung}').join(', '), flex: 3),
          ],
          kachel: (_, p) => ListTile(
            leading: CircleAvatar(child: Text(p.name.isEmpty ? '?' : p.name.characters.first.toUpperCase())),
            title: Text(p.name),
            subtitle: Text([if (p.kontakt.isNotEmpty) p.kontakt, p.stwegText].join('\n')),
            isThreeLine: p.kontakt.isNotEmpty,
            trailing: p.zuPruefen ? const Tooltip(message: 'Zu prüfen', child: Icon(Icons.flag_outlined)) : null,
          ),
        ),
        floatingActionButton: widget.rechte.personenSchreiben
            ? FloatingActionButton.extended(onPressed: _oeffnen, icon: const Icon(Icons.person_add_alt), label: const Text('Neu'))
            : null,
      );
}

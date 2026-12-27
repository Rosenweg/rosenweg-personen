// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../befugnis.dart';
import '../personen.dart';
import 'zusammenfuehren.dart';

/// Eine Person ansehen, anlegen oder aendern. Die Aenderung gilt sofort fuer
/// alle Wohnungen der Person. Das Geburtsdatum gibt es hier nicht; die Notiz
/// nur, wenn die API sie liefert (Ausschuss, Technik/Praesident).
class PersonSeite extends StatefulWidget {
  const PersonSeite({super.key, required this.api, required this.rechte, this.person, required this.notizSichtbar, this.alle = const []});
  final PersonenApi api;
  final RosenwegRechte rechte;
  final Person? person;
  final bool notizSichtbar;

  /// Alle geladenen Personen (zur Auswahl beim Zusammenfuehren).
  final List<Person> alle;

  @override
  State<PersonSeite> createState() => _PersonSeiteState();
}

class _PersonSeiteState extends State<PersonSeite> {
  Person? get _p => widget.person;
  late final _anrede = TextEditingController(text: _p?.anrede);
  late final _vorname = TextEditingController(text: _p?.vorname);
  late final _nachname = TextEditingController(text: _p?.nachname);
  late final _name = TextEditingController(text: _p?.name);
  late final _email = TextEditingController(text: _p?.email);
  late final _telefon = TextEditingController(text: _p?.telefon);
  late final _mobile = TextEditingController(text: _p?.mobile);
  late final _adresse = TextEditingController(text: _p?.adresse);
  late final _notiz = TextEditingController(text: _p?.notiz);
  late bool _pruefen = _p?.zuPruefen ?? false;
  late List<Nummer> _nummern = [...?_p?.nummern];
  bool _nummernGeaendert = false;
  final _form = FormularSteuerung();

  bool get _schreiben => widget.rechte.personenSchreiben;

  @override
  void dispose() {
    for (final c in [_anrede, _vorname, _nachname, _name, _email, _telefon, _mobile, _adresse, _notiz]) {
      c.dispose();
    }
    _form.dispose();
    super.dispose();
  }

  Future<void> _speichern() async {
    final name = _name.text.trim().isNotEmpty ? _name.text.trim() : '${_vorname.text} ${_nachname.text}'.trim();
    final koerper = <String, dynamic>{
      'anrede': _anrede.text.trim(),
      'vorname': _vorname.text.trim(),
      'nachname': _nachname.text.trim(),
      'name': name,
      'email': _email.text.trim(),
      'telefon': _telefon.text.trim(),
      'mobile': _mobile.text.trim(),
      'adresse': _adresse.text.trim(),
      'review_needed': _pruefen,
      if (_nummernGeaendert) 'telefone': [for (final n in _nummern) n.zuJson()],
      if (widget.notizSichtbar) 'notiz': _notiz.text.trim(),
    };
    try {
      if (_p == null) {
        await widget.api.anlegen(koerper);
      } else {
        await widget.api.aendern(_p!.id, koerper);
      }
    } on ApiFehler catch (e) {
      // Schutzregel der API (Konto oder fremde STWEG): verstaendlich erklaeren
      if (e.status == 409 || e.status == 403) {
        throw ApiFehler(
          e.status,
          'Diese Person wohnt auch in einer anderen STWEG oder hat ein eigenes Konto. '
          'Name und Kontaktdaten ändert sie selbst im Profil, oder die Technik. Bitte die Technik fragen.',
          e.json,
        );
      }
      rethrow;
    }
  }

  Future<void> _nummerHinzufuegen() async {
    final nummer = TextEditingController();
    final label = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Weitere Nummer'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: label, decoration: const InputDecoration(labelText: 'Bezeichnung (z. B. Geschäft)')),
          const SizedBox(height: 12),
          TextField(controller: nummer, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Nummer *'), autofocus: true),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hinzufügen')),
        ],
      ),
    );
    final n = nummer.text.trim();
    final l = label.text.trim();
    nummer.dispose();
    label.dispose();
    if (ok != true || n.isEmpty) return;
    setState(() {
      _nummern = [..._nummern, Nummer(typ: 'sonstige', label: l.isEmpty ? null : l, nummer: n)];
      _nummernGeaendert = true;
    });
    _form.markieren();
  }

  Future<void> _zusammenfuehren() async {
    final p = _p!;
    final kandidaten = [for (final a in widget.alle) if (a.id != p.id) a];
    final andere = await auswahlSuchen<Person>(
      context,
      titel: 'Mit welcher Person zusammenführen?',
      suchen: (q) async {
        final s = q.trim().toLowerCase();
        return [for (final a in kandidaten) if (s.isEmpty || '${a.name} ${a.email ?? ''}'.toLowerCase().contains(s)) a].take(50).toList();
      },
      text: (a) => a.name,
      untertitel: (a) => [a.email, a.stwegText].whereType<String>().join(' · '),
      suchHinweis: 'Name oder E-Mail',
    );
    if (andere == null || !mounted) return;
    final fertig = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ZusammenfuehrenSeite(api: widget.api, rechte: widget.rechte, personen: [p, andere]),
    ));
    if (fertig == true && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final neu = _p == null;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(neu ? 'Neue Person' : _p!.name)),
      body: RosenwegInhalt(
        child: RosenwegFormular(
          steuerung: _form,
          speichern: _speichern,
          gespeichert: () => Navigator.of(context).pop(true),
          speichernText: neu ? 'Anlegen' : 'Speichern',
          weitereKnoepfe: [
            if (!neu && _schreiben)
              OutlinedButton.icon(onPressed: _zusammenfuehren, icon: const Icon(Icons.merge_type), label: const Text('Zusammenführen …')),
          ],
          felder: [
            if (!neu) const Hinweis('Eine Änderung gilt sofort für alle Wohnungen dieser Person.'),
            if (!_schreiben) const Hinweis('Sie dürfen Personen ansehen, aber nicht ändern.', art: HinweisArt.warnung),
            TextFeld(name: 'anrede', titel: 'Anrede', controller: _anrede, hinweis: 'z. B. Herr, Frau, Familie', aktiv: _schreiben),
            TextFeld(name: 'vorname', titel: 'Vorname', controller: _vorname, aktiv: _schreiben),
            TextFeld(name: 'nachname', titel: 'Nachname', controller: _nachname, aktiv: _schreiben),
            TextFeld(
              name: 'name',
              titel: 'Name',
              controller: _name,
              pflicht: neu && _vorname.text.isEmpty && _nachname.text.isEmpty,
              hinweis: 'Wie die Person in Listen erscheint. Leer: Vor- und Nachname.',
              aktiv: _schreiben,
            ),
            TextFeld(name: 'email', titel: 'E-Mail', controller: _email, tastatur: TextInputType.emailAddress, pruefen: Pruefen.email, aktiv: _schreiben),
            TextFeld(name: 'telefon', titel: 'Telefon', controller: _telefon, tastatur: TextInputType.phone, aktiv: _schreiben),
            TextFeld(name: 'mobile', titel: 'Mobil', controller: _mobile, tastatur: TextInputType.phone, aktiv: _schreiben),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Weitere Nummern', style: t.titleSmall),
              for (var i = 0; i < _nummern.length; i++)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(_nummern[i].nummer),
                  subtitle: _nummern[i].label == null ? null : Text(_nummern[i].label!),
                  trailing: _schreiben
                      ? IconButton(
                          tooltip: 'Entfernen',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            setState(() {
                              _nummern = [..._nummern]..removeAt(i);
                              _nummernGeaendert = true;
                            });
                            _form.markieren();
                          },
                        )
                      : null,
                ),
              if (_schreiben) TextButton.icon(onPressed: _nummerHinzufuegen, icon: const Icon(Icons.add), label: const Text('Nummer hinzufügen')),
            ]),
            TextFeld(name: 'adresse', titel: 'Adresse', controller: _adresse, zeilen: 2, aktiv: _schreiben),
            if (widget.notizSichtbar)
              TextFeld(
                name: 'notiz',
                titel: 'Notiz (nur Ausschuss und Technik)',
                controller: _notiz,
                zeilen: 3,
                hinweis: 'Nur Sachliches. Keine Gesundheitsdaten, kein Streit.',
                aktiv: _schreiben,
              ),
            SchalterFeld(
              name: 'review_needed',
              titel: 'Zu prüfen',
              erklaerung: 'Markiert die Person, z. B. bei möglicher Dublette.',
              wert: _pruefen,
              geaendert: _schreiben ? (v) => setState(() => _pruefen = v) : (_) {},
            ),
            if (!neu)
              Abschnitt(
                titel: 'Wohnungen',
                symbol: Icons.home_outlined,
                kind: Column(children: [
                  if (_p!.bezuege.isEmpty) const ListTile(title: Text('Keine Wohnung zugeordnet.')),
                  for (final b in _p!.bezuege) ListTile(dense: true, title: Text(b.text)),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}

// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../befugnis.dart';
import '../personen.dart';

/// Konten (Bewohner) und Gruppen – zogen aus Rosenweg Objekte hierher.
/// Ausschuss: Konten der eigenen STWEG, nur Bewohner-/Eigentuemer-Gruppen;
/// Konto loeschen nur Technik/Praesident. Die API prueft alles selbst.
class KontenSeite extends StatelessWidget {
  const KontenSeite({super.key, required this.api, required this.rechte});
  final PersonenApi api;
  final RosenwegRechte rechte;

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Column(children: [
          const TabBar(tabs: [Tab(text: 'Bewohner'), Tab(text: 'Gruppen')]),
          Expanded(
            child: TabBarView(children: [
              _Bewohner(api: api, rechte: rechte),
              _Gruppen(api: api, rechte: rechte),
            ]),
          ),
        ]),
      );
}

/// Gruppen, die Ausschuss/Verwaltung vergeben duerfen.
bool _vergebbar(RosenwegRechte r, String name) => r.technikOderPraesident || RegExp(r'-(bewohner|eigentuemer)$').hasMatch(name.toLowerCase());

class _Bewohner extends StatefulWidget {
  const _Bewohner({required this.api, required this.rechte});
  final PersonenApi api;
  final RosenwegRechte rechte;

  @override
  State<_Bewohner> createState() => _BewohnerState();
}

class _BewohnerState extends State<_Bewohner> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late final _liste = ListenSteuerung<Konto>.lokal(
    alle: widget.api.konten,
    suchText: (k) => '${k.name} ${k.benutzername} ${k.email ?? ''}',
    schluessel: (k) => k.pk,
    sortierung: const ListenSortierung('name'),
    sortierer: {'name': (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())},
    filter: [ListenFilter(id: 'inaktiv', titel: 'Gesperrt', passt: (k) => !k.aktiv)],
  );

  @override
  void dispose() {
    _liste.dispose();
    super.dispose();
  }

  Future<void> _oeffnen(Konto k) async {
    final g = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => KontoSeite(api: widget.api, rechte: widget.rechte, konto: k)));
    if (g == true) await _liste.neuLaden();
  }

  Future<void> _neu() async {
    final g = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => KontoNeuSeite(api: widget.api, rechte: widget.rechte)));
    if (g == true) await _liste.neuLaden();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      body: RosenwegListe<Konto>(
        steuerung: _liste,
        suchHinweis: 'Name, Benutzername oder E-Mail',
        leerText: 'Keine Konten.',
        antippen: _oeffnen,
        spalten: [
          ListenSpalte(id: 'name', titel: 'Name', text: (k) => k.name, flex: 3, sortierbar: true),
          ListenSpalte(id: 'user', titel: 'Benutzername', text: (k) => k.benutzername, flex: 2),
          ListenSpalte(id: 'mail', titel: 'E-Mail', text: (k) => k.email ?? '', flex: 3),
          ListenSpalte(id: 'gruppen', titel: 'Gruppen', text: (k) => k.gruppen.map((g) => g.name).join(', '), flex: 3),
        ],
        kachel: (_, k) => ListTile(
          leading: Icon(k.aktiv ? Icons.person_outline : Icons.person_off_outlined),
          title: Text(k.name),
          subtitle: Text([k.email ?? k.benutzername, k.gruppen.map((g) => g.name).join(', ')].where((s) => s.isNotEmpty).join('\n')),
          isThreeLine: k.gruppen.isNotEmpty,
        ),
      ),
      floatingActionButton: widget.rechte.kontenAendern
          ? FloatingActionButton.extended(onPressed: _neu, icon: const Icon(Icons.person_add_alt), label: const Text('Konto'))
          : null,
    );
  }
}

/// Konto ansehen und aendern. E-Mail und Sperren nur Technik/Praesident.
class KontoSeite extends StatefulWidget {
  const KontoSeite({super.key, required this.api, required this.rechte, required this.konto});
  final PersonenApi api;
  final RosenwegRechte rechte;
  final Konto konto;

  @override
  State<KontoSeite> createState() => _KontoSeiteState();
}

class _KontoSeiteState extends State<KontoSeite> {
  late final _name = TextEditingController(text: widget.konto.name);
  late final _email = TextEditingController(text: widget.konto.email);
  late bool _aktiv = widget.konto.aktiv;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _loeschen() async {
    if (!await loeschenBestaetigen(context, 'Konto',
        text: 'Das Konto von ${widget.konto.name} wird in Authentik gelöscht. Für den Normalfall gibt es die Löschungen mit Frist; das hier ist sofort und endgültig.')) {
      return;
    }
    try {
      await widget.api.kontoLoeschen(widget.konto.pk);
      if (mounted) Navigator.of(context).pop(true);
    } on BestaetigungPerEmail catch (e) {
      if (mounted) await zeigeEmailBestaetigung(context, e);
    } catch (e) {
      if (mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.rechte;
    final admin = r.technikOderPraesident;
    final aendern = r.kontenAendern;
    return Scaffold(
      appBar: AppBar(title: Text(widget.konto.name)),
      body: RosenwegInhalt(
        child: RosenwegFormular(
          speichern: () => widget.api.kontoAendern(widget.konto.pk, {
            'name': _name.text.trim(),
            if (admin) 'email': _email.text.trim(),
            if (admin) 'is_active': _aktiv,
          }),
          gespeichert: () => Navigator.of(context).pop(true),
          weitereKnoepfe: [
            if (admin)
              OutlinedButton.icon(
                onPressed: _loeschen,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Konto löschen'),
              ),
          ],
          felder: [
            if (!aendern) const Hinweis('Sie dürfen Konten ansehen, aber nicht ändern.', art: HinweisArt.warnung),
            TextFeld(name: 'name', titel: 'Name', controller: _name, pflicht: true, aktiv: aendern),
            TextFeld(
              name: 'email',
              titel: 'E-Mail',
              controller: _email,
              pruefen: Pruefen.email,
              hinweis: admin ? null : 'Die E-Mail ändert nur die Technik.',
              aktiv: aendern && admin,
            ),
            TextFeld(titel: 'Benutzername', anfangswert: widget.konto.benutzername, aktiv: false),
            if (admin) SchalterFeld(name: 'is_active', titel: 'Konto aktiv', wert: _aktiv, geaendert: (v) => setState(() => _aktiv = v)),
            Abschnitt(
              titel: 'Gruppen',
              symbol: Icons.groups_outlined,
              erklaerung: 'Gruppen ändert man unter „Gruppen“.',
              kind: Column(children: [
                if (widget.konto.gruppen.isEmpty) const ListTile(title: Text('Keine Gruppen.')),
                for (final g in widget.konto.gruppen) ListTile(dense: true, title: Text(g.name)),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

/// Neues Konto (ohne Passwort; die Person setzt es selbst ueber „Passwort vergessen“).
class KontoNeuSeite extends StatefulWidget {
  const KontoNeuSeite({super.key, required this.api, required this.rechte});
  final PersonenApi api;
  final RosenwegRechte rechte;

  @override
  State<KontoNeuSeite> createState() => _KontoNeuSeiteState();
}

class _KontoNeuSeiteState extends State<KontoNeuSeite> {
  final _benutzer = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  List<Gruppe> _gruppen = const [];
  Gruppe? _gruppe;

  @override
  void initState() {
    super.initState();
    widget.api.gruppen().then((l) {
      if (mounted) setState(() => _gruppen = [for (final g in l) if (_vergebbar(widget.rechte, g.name)) g]);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _benutzer.dispose();
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Neues Konto')),
        body: RosenwegInhalt(
          child: RosenwegFormular(
            speichernText: 'Anlegen',
            speichern: () => widget.api.kontoAnlegen(
              benutzername: _benutzer.text.trim().toLowerCase(),
              name: _name.text.trim(),
              email: _email.text.trim(),
              gruppen: [if (_gruppe != null) _gruppe!.pk],
            ),
            gespeichert: () => Navigator.of(context).pop(true),
            felder: [
              TextFeld(name: 'username', titel: 'Benutzername', controller: _benutzer, pflicht: true, hinweis: 'vorname.nachname, nur a–z und 0–9'),
              TextFeld(name: 'name', titel: 'Name', controller: _name, pflicht: true),
              TextFeld(name: 'email', titel: 'E-Mail', controller: _email, pflicht: true, pruefen: Pruefen.email, tastatur: TextInputType.emailAddress),
              AuswahlFeld<Gruppe>(
                titel: 'Gruppe',
                optionen: {for (final g in _gruppen) g: g.name},
                wert: _gruppe,
                geaendert: (g) => setState(() => _gruppe = g),
                hinweis: 'Das Passwort setzt die Person selbst über „Passwort vergessen“.',
              ),
            ],
          ),
        ),
      );
}

class _Gruppen extends StatefulWidget {
  const _Gruppen({required this.api, required this.rechte});
  final PersonenApi api;
  final RosenwegRechte rechte;

  @override
  State<_Gruppen> createState() => _GruppenState();
}

class _GruppenState extends State<_Gruppen> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late final _liste = ListenSteuerung<Gruppe>.lokal(
    alle: () async => [for (final g in await widget.api.gruppen()) if (_vergebbar(widget.rechte, g.name)) g],
    suchText: (g) => g.name,
    schluessel: (g) => g.pk,
    sortierung: const ListenSortierung('name'),
    sortierer: {'name': (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())},
  );

  @override
  void dispose() {
    _liste.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RosenwegListe<Gruppe>(
      steuerung: _liste,
      suchHinweis: 'Gruppe suchen',
      leerText: 'Keine Gruppen.',
      leerSymbol: Icons.groups_outlined,
      antippen: (g) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => GruppeSeite(api: widget.api, rechte: widget.rechte, gruppe: g))),
      spalten: [ListenSpalte(id: 'name', titel: 'Gruppe', text: (g) => g.name, sortierbar: true)],
      kachel: (_, g) => ListTile(leading: const Icon(Icons.groups_outlined), title: Text(g.name)),
    );
  }
}

/// Mitglieder einer Gruppe, hinzufuegen und entfernen.
class GruppeSeite extends StatefulWidget {
  const GruppeSeite({super.key, required this.api, required this.rechte, required this.gruppe});
  final PersonenApi api;
  final RosenwegRechte rechte;
  final Gruppe gruppe;

  @override
  State<GruppeSeite> createState() => _GruppeSeiteState();
}

class _GruppeSeiteState extends State<GruppeSeite> {
  Gruppe? _g;
  Object? _fehler;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    setState(() => _fehler = null);
    try {
      final g = await widget.api.gruppe(widget.gruppe.pk);
      if (mounted) setState(() => _g = g);
    } catch (e) {
      if (mounted) setState(() => _fehler = e);
    }
  }

  Future<void> _tun(Future<void> Function() a) async {
    try {
      await a();
    } catch (e) {
      if (mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    }
    await _laden();
  }

  Future<void> _hinzufuegen() async {
    final k = await auswahlSuchen<Konto>(
      context,
      titel: 'Konto hinzufügen',
      suchen: (q) async {
        final s = q.trim().toLowerCase();
        final alle = await widget.api.konten();
        return [for (final k in alle) if (s.isEmpty || '${k.name} ${k.email ?? ''}'.toLowerCase().contains(s)) k].take(50).toList();
      },
      text: (k) => k.name,
      untertitel: (k) => k.email,
    );
    if (k != null) await _tun(() => widget.api.gruppeHinzufuegen(widget.gruppe.pk, k.pk));
  }

  @override
  Widget build(BuildContext context) {
    final g = _g;
    final aendern = widget.rechte.kontenAendern;
    return Scaffold(
      appBar: AppBar(title: Text(widget.gruppe.name)),
      body: _fehler != null
          ? FehlerAnzeige(text: fehlerText(_fehler!), nochmals: _laden)
          : g == null
              ? const LadeAnzeige()
              : RosenwegInhalt(
                  child: ListView(children: [
                    if (g.mitglieder.isEmpty) const ListTile(title: Text('Keine Mitglieder.')),
                    for (final m in g.mitglieder)
                      ListTile(
                        title: Text(m.name),
                        subtitle: Text(m.email ?? m.benutzername),
                        trailing: aendern
                            ? IconButton(
                                tooltip: 'Aus Gruppe entfernen',
                                icon: const Icon(Icons.person_remove_outlined),
                                onPressed: () async {
                                  if (await frage(context, 'Entfernen?', '${m.name} aus ${g.name} entfernen?', ja: 'Entfernen')) {
                                    await _tun(() => widget.api.gruppeEntfernen(g.pk, m.pk));
                                  }
                                },
                              )
                            : null,
                      ),
                  ]),
                ),
      floatingActionButton: aendern ? FloatingActionButton.extended(onPressed: _hinzufuegen, icon: const Icon(Icons.person_add_alt), label: const Text('Hinzufügen')) : null,
    );
  }
}

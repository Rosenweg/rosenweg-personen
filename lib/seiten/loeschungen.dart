// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../befugnis.dart';
import '../personen.dart';

/// Konto-Loeschungen begleiten.
///
/// Ablauf (API): Wird jemand aus der letzten Wohnung entfernt, wird das Konto
/// vorgemerkt: 30 Tage Frist, am Tag 23 eine Erinnerung per Mail. Danach loescht
/// die Anlage das Konto samt Telefonanlage, Mailbox und Karten.
///
///  * Stoppen und Timer verlaengern: wer das Recht `loeschungen` schreibend hat
///    (Ausschuss und Verwaltung nur ihrer STWEG, die API prueft das)
///  * Eintrag entfernen: nur Technik
///  * Sofort loeschen: nur Technik/Praesident, mit frischer Konto-Anmeldung
///    (nie mit der Karte); die App loest die Neu-Anmeldung selbst aus
///  * „Manuell zu pruefen“: Konten mit weiteren Gruppen, die nie automatisch
///    geloescht werden
class LoeschungenSeite extends StatefulWidget {
  const LoeschungenSeite({super.key, required this.api, required this.rechte});
  final PersonenApi api;
  final RosenwegRechte rechte;

  @override
  State<LoeschungenSeite> createState() => _LoeschungenSeiteState();
}

class _LoeschungenSeiteState extends State<LoeschungenSeite> {
  List<Loeschung>? _liste;
  List<Nachlauf> _nachlauf = const [];
  List<Verlauf> _verlauf = const [];
  Object? _fehler;
  bool _arbeitet = false;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    setState(() => _fehler = null);
    try {
      final l = await widget.api.loeschungen();
      // Nachlauf und Verlauf sind Zugabe: ein Fehler dort stoert die Liste nicht
      final n = await widget.api.nachlauf().catchError((Object _) => <Nachlauf>[]);
      final v = await widget.api.verlauf().catchError((Object _) => <Verlauf>[]);
      if (!mounted) return;
      setState(() {
        _liste = l;
        _nachlauf = n;
        _verlauf = v;
      });
    } catch (e) {
      if (mounted) setState(() => _fehler = e);
    }
  }

  /// Fuehrt [aktion] aus, meldet das Ergebnis und laedt neu.
  Future<void> _tun(Future<void> Function() aktion, String erfolg) async {
    setState(() => _arbeitet = true);
    try {
      await aktion();
      if (mounted) zeigeMeldung(context, erfolg);
    } on BestaetigungPerEmail catch (e) {
      if (mounted) await zeigeEmailBestaetigung(context, e);
    } catch (e) {
      if (mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    }
    if (mounted) setState(() => _arbeitet = false);
    await _laden();
  }

  Future<void> _stoppen(Loeschung l) async {
    if (!await frage(context, 'Löschung stoppen?', 'Das Konto von ${l.anzeigeName} bleibt bestehen. Sie können den Timer später wieder starten.', ja: 'Stoppen')) return;
    await _tun(() => widget.api.stoppen(l.id), 'Gestoppt: ${l.anzeigeName}.');
  }

  Future<void> _verlaengern(Loeschung l) async {
    await _tun(() => widget.api.verlaengern(l.id), 'Timer läuft wieder: 30 Tage für ${l.anzeigeName}.');
  }

  Future<void> _entfernen(Loeschung l) async {
    if (!await loeschenBestaetigen(context, 'Eintrag',
        text: 'Der Eintrag von ${l.anzeigeName} verschwindet aus der Liste. Das Konto wird nicht gelöscht, aber auch nicht mehr automatisch vorgemerkt.',
        ja: 'Entfernen')) {
      return;
    }
    await _tun(() => widget.api.eintragEntfernen(l.id), 'Eintrag entfernt.');
  }

  /// Sofort loeschen: erst Rueckfrage, dann – falls noetig – frische Anmeldung
  /// mit dem Konto (nicht mit der Karte), dann die Loeschung.
  Future<void> _sofort(Loeschung l) async {
    final ok = await frage(
      context,
      'Sofort löschen?',
      'Das Konto von ${l.anzeigeName} wird jetzt gelöscht, danach Telefonanlage, Mailbox und Karten. '
      'Das lässt sich nicht rückgängig machen.\n\n'
      'Dazu müssen Sie sich neu mit Ihrem Rosenweg-Konto anmelden (nicht mit der Karte).',
      ja: 'Sofort löschen',
      gefaehrlich: true,
    );
    if (!ok || !mounted) return;
    final r = widget.rechte;
    if (!r.hatStufe(Anmeldestufe.kontoFrisch)) {
      if (!await r.bestaetigen()) {
        if (mounted) zeigeMeldung(context, 'Ohne neue Anmeldung wird nichts gelöscht.');
        return;
      }
    }
    if (!mounted) return;
    setState(() => _arbeitet = true);
    try {
      // Sagt die API trotzdem „bitte neu anmelden“ (Frist abgelaufen), einmal nochmals
      final erg = await mitBestaetigung<bool>(context, () async {
        await widget.api.sofortLoeschen(l.id);
        return true;
      }, rechte: r);
      if (mounted && erg != null) zeigeMeldung(context, 'Gelöscht: ${l.anzeigeName}.');
    } catch (e) {
      if (mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    }
    if (mounted) setState(() => _arbeitet = false);
    await _laden();
  }

  @override
  Widget build(BuildContext context) {
    if (_fehler != null) return FehlerAnzeige(text: fehlerText(_fehler!), nochmals: _laden);
    final alle = _liste;
    if (alle == null) return const LadeAnzeige();
    final vorgemerkt = [for (final l in alle) if (!l.manuell) l];
    final manuell = [for (final l in alle) if (l.manuell) l];
    return RefreshIndicator(
      onRefresh: _laden,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        const Hinweis(
          'Wer aus der letzten Wohnung entfernt wird, dessen Konto wird nach 30 Tagen gelöscht. '
          'Am Tag 23 bekommt die Person eine Erinnerung per E-Mail. Bis dahin lässt sich die Löschung stoppen oder der Timer neu starten.',
        ),
        if (_arbeitet) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
        const SizedBox(height: 12),
        Abschnitt(
          titel: 'Vorgemerkt (${vorgemerkt.length})',
          symbol: Icons.schedule,
          kind: vorgemerkt.isEmpty
              ? const ListTile(title: Text('Keine Konten vorgemerkt.'))
              : Column(children: [for (final l in vorgemerkt) _Zeile(l, widget.rechte, this)]),
        ),
        Abschnitt(
          titel: 'Manuell zu prüfen (${manuell.length})',
          symbol: Icons.fact_check_outlined,
          erklaerung: 'Diese Konten haben weitere Gruppen (Ausschuss, Verwaltung, Technik …) und werden nie automatisch gelöscht.',
          kind: manuell.isEmpty
              ? const ListTile(title: Text('Nichts zu prüfen.'))
              : Column(children: [for (final l in manuell) _Zeile(l, widget.rechte, this)]),
        ),
        if (_nachlauf.isNotEmpty)
          Abschnitt(
            titel: 'Anlage erneut bereinigen (${_nachlauf.length})',
            symbol: Icons.sync_problem,
            erklaerung: 'Das Konto ist gelöscht, aber ein Schritt danach ist nicht gelungen. Die Anlage versucht es selbst wieder; hier geht es sofort.',
            kind: Column(children: [
              for (final n in _nachlauf)
                ListTile(
                  title: Text(n.name.isEmpty ? n.email : n.name),
                  subtitle: Text([
                    '${n.bereichText}${n.stweg == null ? '' : ' · STWEG ${n.stweg}'}',
                    if (n.offen.isNotEmpty) 'Offen: ${n.offen.join(', ')}',
                    '${n.versuche} Versuche${n.fehler == null ? '' : ' · ${n.fehler}'}',
                  ].join('\n')),
                  isThreeLine: true,
                  trailing: widget.rechte.loeschungenAendern
                      ? TextButton(
                          onPressed: _arbeitet ? null : () => _tun(() => widget.api.nachlaufJetzt(n.id), 'Erneut versucht.'),
                          child: const Text('Jetzt bereinigen'),
                        )
                      : null,
                ),
            ]),
          ),
        Abschnitt(
          titel: 'Verlauf',
          symbol: Icons.history,
          kind: _verlauf.isEmpty
              ? const ListTile(title: Text('Noch nichts geschehen.'))
              : Column(children: [
                  for (final v in _verlauf.take(30))
                    ListTile(
                      dense: true,
                      title: Text('${v.aktionText}${v.ziel == null ? '' : ' · ${v.ziel}'}'),
                      subtitle: Text([
                        if (v.zeit != null) '${datumText(v.zeit!)} ${zeitText(TimeOfDay.fromDateTime(v.zeit!))}',
                        if (v.wer != null) v.wer!,
                        if (v.detail != null) v.detail!,
                      ].join(' · ')),
                    ),
                ]),
        ),
      ]),
    );
  }
}

class _Zeile extends StatelessWidget {
  const _Zeile(this.l, this.rechte, this.seite);
  final Loeschung l;
  final RosenwegRechte rechte;
  final _LoeschungenSeiteState seite;

  String _frist() {
    if (l.manuell) return l.grund ?? 'Hat weitere Gruppen';
    if (l.gestoppt) return 'Gestoppt – das Konto bleibt';
    final g = l.geplant;
    if (g == null) return '';
    final t = l.tage();
    final wann = t == null ? '' : (t < 0 ? ' (überfällig)' : t == 0 ? ' (heute)' : ' (in $t Tagen)');
    return 'Löschung am ${datumText(g)}$wann';
  }

  @override
  Widget build(BuildContext context) {
    final aendern = rechte.loeschungenAendern;
    final menu = <PopupMenuEntry<String>>[
      if (aendern && !l.manuell && !l.gestoppt) const PopupMenuItem(value: 'stoppen', child: Text('Löschung stoppen')),
      if (aendern && !l.manuell) PopupMenuItem(value: 'verlaengern', child: Text(l.gestoppt ? 'Wieder aktivieren (+30 Tage)' : 'Timer neu starten (+30 Tage)')),
      if (rechte.nurTechnik) const PopupMenuItem(value: 'entfernen', child: Text('Eintrag entfernen')),
      if (rechte.technikOderPraesident) const PopupMenuItem(value: 'sofort', child: Text('Sofort löschen …')),
    ];
    return ListTile(
      leading: Icon(l.manuell ? Icons.fact_check_outlined : l.gestoppt ? Icons.pause_circle_outline : Icons.schedule),
      title: Text(l.anzeigeName),
      subtitle: Text([
        '${l.email}${l.stweg == null ? '' : ' · STWEG ${l.stweg}'}',
        _frist(),
        if (l.erinnert && !l.gestoppt && !l.manuell) 'Erinnerung gesendet',
        if (l.nochInKontakten && !l.manuell) 'Die Adresse steht noch in Kontakten',
      ].where((s) => s.isNotEmpty).join('\n')),
      isThreeLine: true,
      trailing: menu.isEmpty
          ? null
          : PopupMenuButton<String>(
              tooltip: 'Aktionen',
              enabled: !seite._arbeitet,
              onSelected: (w) => switch (w) {
                'stoppen' => seite._stoppen(l),
                'verlaengern' => seite._verlaengern(l),
                'entfernen' => seite._entfernen(l),
                _ => seite._sofort(l),
              },
              itemBuilder: (_) => menu,
            ),
    );
  }
}

// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../befugnis.dart';
import '../personen.dart';
import 'dubletten.dart';
import 'konten.dart';
import 'loeschungen.dart';
import 'personen_liste.dart';

/// Die App nach der Anmeldung. Bereiche – auf dem Handy unten, am Computer
/// links:
///
///  * Personen: Liste, Suche, anlegen, bearbeiten, Export (CSV, mit Protokoll)
///  * Dubletten: Kandidaten der API, Vorschau, Zusammenfuehren
///  * Löschungen: vorgemerkte Konto-Löschungen, „Manuell zu prüfen“, Anlage
///    erneut bereinigen, Verlauf; Sofort löschen nur Technik/Praesident mit
///    frischer Konto-Anmeldung
///  * Konten: Bewohner und Gruppen (zogen aus Objekte hierher)
///
/// Immer blau, ohne Umschalten. Ohne das Seitenrecht `wohnungsverwaltung`
/// kommt niemand hinein. Es werden keine Personendaten auf dem Geraet
/// gespeichert (nur im Speicher, solange die App laeuft).
class Haupt extends StatefulWidget {
  const Haupt({super.key, required this.sitzung, this.hintergrund});
  final RosenwegSitzung sitzung;

  /// Abfrage im Hintergrund beim System anmelden (main.dart); null = nicht
  /// (Attrappe, Tests).
  final Future<void> Function()? hintergrund;

  @override
  State<Haupt> createState() => _HauptState();
}

class _HauptState extends State<Haupt> {
  late final api = PersonenApi(widget.sitzung.api);

  @override
  void initState() {
    super.initState();
    final r = widget.sitzung.rechte;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !r.geladen && !r.laedt) r.laden().then((_) {}, onError: (_) {});
    });
    if (widget.hintergrund != null) r.addListener(_benachrichtigungen);
  }

  bool _eingerichtet = false;

  /// Sobald feststeht, dass die Person Konto-Loeschungen sehen darf:
  /// Benachrichtigungen einrichten, Abfrage im Hintergrund anmelden, beim
  /// ersten Mal um Erlaubnis fragen. Ohne das Recht nichts.
  Future<void> _benachrichtigungen() async {
    final s = widget.sitzung;
    if (_eingerichtet || !mounted || widget.hintergrund == null || s.rechte.stand == null || !s.rechte.loeschungenSehen) return;
    _eingerichtet = true;
    try {
      s.vorAbmelden(() => HintergrundAbfrage.abmelden(s.app));
      await Benachrichtigung.einrichten(s.app);
      await widget.hintergrund?.call();
      final sp = await AppSpeicher.app();
      if (await sp.lesen('erlaubnis-gefragt') != true) {
        await sp.schreiben('erlaubnis-gefragt', true);
        await Benachrichtigung.erlaubnisFragen();
      }
    } catch (e) {
      Protokoll.schreiben('Benachrichtigungen', e);
    }
  }

  @override
  void dispose() {
    if (widget.hintergrund != null) widget.sitzung.rechte.removeListener(_benachrichtigungen);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.sitzung;
    return ListenableBuilder(
      listenable: s.rechte,
      builder: (context, _) {
        final r = s.rechte;
        if (r.stand == null) {
          return _Rahmen(
            sitzung: s,
            kind: r.fehler != null
                ? FehlerAnzeige(text: fehlerText(r.fehler!), nochmals: () => r.laden(neu: true).then((_) {}, onError: (_) {}))
                : const LadeAnzeige(text: 'Berechtigungen werden geprüft …'),
          );
        }
        if (!r.zugang) {
          return _Rahmen(
            sitzung: s,
            kind: const KeineBerechtigungAnzeige(
              text: 'Rosenweg Personen ist für Ausschuss, Verwaltung, Technik und Präsident. '
                  'Wenn Sie die App brauchen, melden Sie sich bitte bei der Technik oder beim Ausschuss.',
            ),
          );
        }
        final ziele = [
          GeruestZiel(
            titel: 'Personen',
            symbol: Icons.people_outline,
            gewaehltSymbol: Icons.people,
            seite: (_) => PersonenSeite(api: api, rechte: r),
          ),
          if (r.personenSchreiben)
            GeruestZiel(
              titel: 'Dubletten',
              symbol: Icons.merge_type,
              seite: (_) => DublettenSeite(api: api, rechte: r),
            ),
          if (r.loeschungenSehen)
            GeruestZiel(
              titel: 'Löschungen',
              symbol: Icons.person_remove_outlined,
              gewaehltSymbol: Icons.person_remove,
              seite: (_) => LoeschungenSeite(api: api, rechte: r),
            ),
          if (r.kontenSehen)
            GeruestZiel(
              titel: 'Konten',
              symbol: Icons.manage_accounts_outlined,
              gewaehltSymbol: Icons.manage_accounts,
              seite: (_) => KontenSeite(api: api, rechte: r),
            ),
        ];
        return RosenwegGeruest(
          titel: Text(s.app.name),
          logo: Padding(padding: const EdgeInsets.all(10), child: FarbLogo(sitzung: s, klein: true)),
          sitzung: s,
          ziele: ziele,
        );
      },
    );
  }
}

/// Geruest ohne Bereiche (Laden, Fehler, kein Zugang).
class _Rahmen extends StatelessWidget {
  const _Rahmen({required this.sitzung, required this.kind});
  final RosenwegSitzung sitzung;
  final Widget kind;

  @override
  Widget build(BuildContext context) => RosenwegGeruest(
        titel: Text(sitzung.app.name),
        logo: Padding(padding: const EdgeInsets.all(10), child: FarbLogo(sitzung: sitzung, klein: true)),
        sitzung: sitzung,
        inhalt: kind,
      );
}

// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:rosenweg_basis/rosenweg_basis.dart';

/// Seitenrechte der API (api/server.js, `requirePermission`).
const rechtPersonen = 'wohnungsverwaltung';
const rechtLoeschungen = 'loeschungen';
const rechtKonten = 'bewohner-verwaltung';

String? _t(Object? v) {
  final s = v?.toString().trim();
  return s == null || s.isEmpty ? null : s;
}

int _i(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);

DateTime? _d(Object? v) => v == null ? null : DateTime.tryParse('$v')?.toLocal();

/// Weitere Nummer einer Person (Typ, Bezeichnung, Nummer).
class Nummer {
  const Nummer({required this.typ, this.label, required this.nummer});
  final String typ;
  final String? label;
  final String nummer;

  factory Nummer.aus(Map<String, dynamic> j) =>
      Nummer(typ: _t(j['typ']) ?? 'sonstige', label: _t(j['label']), nummer: _t(j['nummer']) ?? '');

  Map<String, dynamic> zuJson() => {'typ': typ, if (label != null) 'label': label, 'nummer': nummer};
}

/// Wohnung, an der eine Person als Kontakt haengt.
class Bezug {
  const Bezug({required this.stweg, required this.wohnung, this.rolle});
  final int stweg;
  final String wohnung;
  final String? rolle;

  factory Bezug.aus(Map<String, dynamic> j) =>
      Bezug(stweg: _i(j['stweg']), wohnung: _t(j['bezeichnung']) ?? '–', rolle: _t(j['rolle']));

  String get text => 'STWEG $stweg · $wohnung${rolle == null ? '' : ' · $rolle'}';
}

/// Person aus `GET /api/personen`. Das Geburtsdatum kennt die App nicht
/// (Entscheid Stefan 28.11.2026); sie liest und schreibt es nie.
class Person {
  const Person({
    required this.id,
    required this.name,
    this.vorname,
    this.nachname,
    this.anrede,
    this.email,
    this.telefon,
    this.mobile,
    this.adresse,
    this.notiz,
    this.zuPruefen = false,
    this.nummern = const [],
    this.bezuege = const [],
  });

  final int id;
  final String name;
  final String? vorname, nachname, anrede, email, telefon, mobile, adresse, notiz;
  final bool zuPruefen;
  final List<Nummer> nummern;
  final List<Bezug> bezuege;

  factory Person.aus(Map<String, dynamic> j) => Person(
        id: _i(j['id']),
        name: _t(j['name']) ?? '(ohne Namen)',
        vorname: _t(j['vorname']),
        nachname: _t(j['nachname']),
        anrede: _t(j['anrede']),
        email: _t(j['email']),
        telefon: _t(j['telefon']),
        mobile: _t(j['mobile']),
        adresse: _t(j['adresse']),
        notiz: _t(j['notiz']),
        zuPruefen: j['review_needed'] == true,
        nummern: [
          for (final n in (j['telefone'] is List ? j['telefone'] as List : const []))
            if (n is Map<String, dynamic>) Nummer.aus(n),
        ],
        bezuege: [
          for (final w in (j['wohnungen'] is List ? j['wohnungen'] as List : const []))
            if (w is Map<String, dynamic>) Bezug.aus(w),
        ],
      );

  /// Eine Zeile unter dem Namen: E-Mail, Telefon.
  String get kontakt => [email, mobile ?? telefon].whereType<String>().join(' · ');

  String get stwegText {
    final s = {for (final b in bezuege) b.stweg}.toList()..sort();
    return s.isEmpty ? 'ohne Wohnung' : 'STWEG ${s.join(', ')}';
  }

  /// Felder, die beim Zusammenfuehren aus der anderen Person uebernommen
  /// werden (wie die API: nur wo diese Person leer ist).
  List<String> uebernimmtVon(Person andere) => [
        if (vorname == null && andere.vorname != null) 'Vorname',
        if (nachname == null && andere.nachname != null) 'Nachname',
        if (anrede == null && andere.anrede != null) 'Anrede',
        if (email == null && andere.email != null) 'E-Mail',
        if (telefon == null && andere.telefon != null) 'Telefon',
        if (mobile == null && andere.mobile != null) 'Mobil',
        if (adresse == null && andere.adresse != null) 'Adresse',
      ];
}

/// Antwort von `GET /api/personen`: Personen und welche Felder die Person sieht.
class PersonenListe {
  const PersonenListe(this.personen, {this.notizSichtbar = false});
  final List<Person> personen;
  final bool notizSichtbar;
}

/// Zwei oder mehr moegliche Dubletten (`GET /api/personen-dedup/kandidaten`).
class Dublette {
  const Dublette({required this.art, required this.schluessel, required this.personen});
  final String art;
  final String schluessel;
  final List<Person> personen;

  factory Dublette.aus(Map<String, dynamic> j) => Dublette(
        art: _t(j['art']) ?? 'exakt',
        schluessel: _t(j['schlüssel']) ?? _t(j['schluessel']) ?? '',
        personen: [
          for (final p in (j['personen'] is List ? j['personen'] as List : const []))
            if (p is Map<String, dynamic>) Person.aus(p),
        ],
      );

  String get artText => switch (art) {
        'exakt' => 'Gleicher Name',
        'token' => 'Gleiche Namensteile, andere Reihenfolge',
        'email' => 'Gleiche E-Mail, anderer Name',
        _ => art,
      };
}

/// Vorschau „Wo wird die Person verwendet?“ (`GET /api/personen/:id/verwendung`).
class Verwendung {
  const Verwendung({required this.name, this.wohnungen = const [], this.verweise = const {}, this.hatKonto = false, this.geschuetzt = false});
  final String name;
  final List<Bezug> wohnungen;

  /// Bezeichnung → Anzahl (Vollmachten, Reklamationen, WhatsApp, Rufgruppen …).
  final Map<String, int> verweise;
  final bool hatKonto;

  /// Fuer diese Person darf nur die Technik zusammenfuehren (eigenes Konto
  /// oder Wohnung in einer fremden STWEG).
  final bool geschuetzt;

  factory Verwendung.aus(Map<String, dynamic> j) => Verwendung(
        name: _t((j['person'] as Map?)?['name']) ?? '',
        wohnungen: [
          for (final w in (j['wohnungen'] is List ? j['wohnungen'] as List : const []))
            if (w is Map<String, dynamic>) Bezug.aus(w),
        ],
        verweise: {
          for (final v in (j['verweise'] is List ? j['verweise'] as List : const []))
            if (v is Map) '${v['text']}': _i(v['anzahl']),
        },
        hatKonto: j['hat_konto'] == true,
        geschuetzt: j['geschuetzt'] == true,
      );
}

/// Vorgemerkte Konto-Loeschung (`GET /api/admin/pending-deletions`).
class Loeschung {
  const Loeschung({
    required this.id,
    required this.email,
    required this.name,
    this.stweg,
    this.geplant,
    this.gestoppt = false,
    this.manuell = false,
    this.grund,
    this.erinnert = false,
    this.nochInKontakten = false,
  });
  final int id;
  final String email;
  final String name;
  final int? stweg;
  final DateTime? geplant;
  final bool gestoppt, manuell, erinnert, nochInKontakten;
  final String? grund;

  factory Loeschung.aus(Map<String, dynamic> j) => Loeschung(
        id: _i(j['id']),
        email: _t(j['email']) ?? '',
        name: _t(j['name']) ?? '',
        stweg: j['stweg'] == null ? null : _i(j['stweg']),
        geplant: _d(j['scheduled_at']),
        gestoppt: j['cancelled'] == true,
        manuell: j['manuell_pruefen'] == true,
        grund: _t(j['grund']),
        erinnert: j['reminder_sent'] == true,
        nochInKontakten: j['still_in_kontakte'] == true,
      );

  String get anzeigeName => name.isEmpty ? email : name;

  /// Tage bis zur Loeschung (negativ: ueberfaellig).
  int? tage([DateTime? jetzt]) => geplant?.difference(jetzt ?? DateTime.now()).inDays;
}

/// Schritt nach der Loeschung, der nicht gelang (Anlage, Mailbox, Karten).
class Nachlauf {
  const Nachlauf({required this.id, required this.email, required this.name, this.stweg, required this.bereich, this.offen = const [], this.versuche = 0, this.fehler});
  final int id;
  final String email, name, bereich;
  final int? stweg;
  final List<String> offen;
  final int versuche;
  final String? fehler;

  factory Nachlauf.aus(Map<String, dynamic> j) => Nachlauf(
        id: _i(j['id']),
        email: _t(j['email']) ?? '',
        name: _t(j['name']) ?? '',
        stweg: j['stweg'] == null ? null : _i(j['stweg']),
        bereich: _t(j['bereich']) ?? '',
        offen: [for (final o in (j['offen'] is List ? j['offen'] as List : const [])) '$o'],
        versuche: _i(j['versuche']),
        fehler: _t(j['letzter_fehler']),
      );

  String get bereichText => switch (bereich) {
        'anlage' => 'Telefonanlage',
        'mailbox' => 'Mailbox',
        'karten' => 'Karten',
        _ => bereich,
      };
}

/// Eintrag im Verlauf (`admin_protokoll`).
class Verlauf {
  const Verlauf({this.zeit, required this.aktion, this.ziel, this.detail, this.wer});
  final DateTime? zeit;
  final String aktion;
  final String? ziel, detail, wer;

  factory Verlauf.aus(Map<String, dynamic> j) => Verlauf(
        zeit: _d(j['zeit']),
        aktion: _t(j['aktion']) ?? '',
        ziel: _t(j['ziel']),
        detail: _t(j['detail']),
        wer: _t(j['name']) ?? _t(j['email']),
      );

  String get aktionText => switch (aktion) {
        'gestoppt' => 'gestoppt',
        'timer-30-tage' => 'Timer +30 Tage',
        'entfernt' => 'Eintrag entfernt',
        'sofort-geloescht' => 'sofort gelöscht',
        'aufraeumen' => 'aufgeräumt',
        _ => aktion,
      };
}

/// Konto in Authentik (Bereich „Bewohner“).
class Konto {
  const Konto({required this.pk, required this.benutzername, required this.name, this.email, this.aktiv = true, this.gruppen = const []});
  final int pk;
  final String benutzername, name;
  final String? email;
  final bool aktiv;
  final List<({String pk, String name})> gruppen;

  factory Konto.aus(Map<String, dynamic> j) => Konto(
        pk: _i(j['pk']),
        benutzername: _t(j['username']) ?? '',
        name: _t(j['name']) ?? _t(j['username']) ?? '',
        email: _t(j['email']),
        aktiv: j['is_active'] != false,
        gruppen: [
          for (final g in (j['groups_obj'] is List ? j['groups_obj'] as List : const []))
            if (g is Map) (pk: '${g['pk']}', name: '${g['name']}'),
        ],
      );
}

/// Gruppe in Authentik.
class Gruppe {
  const Gruppe({required this.pk, required this.name, this.mitglieder = const []});
  final String pk, name;
  final List<Konto> mitglieder;

  factory Gruppe.aus(Map<String, dynamic> j) => Gruppe(
        pk: '${j['pk']}',
        name: _t(j['name']) ?? '',
        mitglieder: [
          for (final u in (j['users'] is List ? j['users'] as List : const []))
            if (u is Map<String, dynamic>) Konto.aus(u),
        ],
      );
}

/// Alle Aufrufe der App an die Haupt-API. Nichts davon wird gespeichert:
/// Personendaten liegen nie auf dem Geraet (Entscheid Stefan 28.11.2026).
class PersonenApi {
  PersonenApi(this.api);
  final RosenwegApi api;

  // Personen
  Future<PersonenListe> personen() async {
    final j = await api.objekt('/api/personen');
    final felder = j['felder'];
    return PersonenListe(
      [for (final p in (j['personen'] is List ? j['personen'] as List : const [])) if (p is Map<String, dynamic>) Person.aus(p)],
      notizSichtbar: felder is Map && felder['notiz'] == true,
    );
  }

  Future<void> anlegen(Map<String, dynamic> k) => api.post('/api/personen', k);
  Future<void> aendern(int id, Map<String, dynamic> k) => api.put('/api/personen/$id', k);

  // Dubletten
  Future<List<Dublette>> dubletten() async {
    final j = await api.objekt('/api/personen-dedup/kandidaten');
    return [for (final k in (j['kandidaten'] is List ? j['kandidaten'] as List : const [])) if (k is Map<String, dynamic>) Dublette.aus(k)];
  }

  Future<Verwendung> verwendung(int id) async => Verwendung.aus(await api.objekt('/api/personen/$id/verwendung'));

  /// Fuehrt [weg] in [bleibt] zusammen. Mit der Karte: 202, siehe
  /// [BestaetigungPerEmail] (die Aktion wartet auf die Mail).
  Future<void> zusammenfuehren({required int bleibt, required int weg}) =>
      api.post('/api/personen/merge', {'keep_id': bleibt, 'merge_id': weg});

  /// Protokolleintrag zum Export (die Datei erzeugt die App selbst).
  Future<void> exportProtokollieren(int anzahl) =>
      api.post('/api/objekte/export', {'art': 'personen', 'format': 'csv', 'anzahl': anzahl});

  // Loeschungen
  Future<List<Loeschung>> loeschungen() async {
    final j = await api.objekt('/api/admin/pending-deletions');
    return [for (final d in (j['deletions'] is List ? j['deletions'] as List : const [])) if (d is Map<String, dynamic>) Loeschung.aus(d)];
  }

  Future<List<Nachlauf>> nachlauf() async {
    final j = await api.objekt('/api/admin/pending-deletions/nachlauf');
    return [for (final d in (j['eintraege'] is List ? j['eintraege'] as List : const [])) if (d is Map<String, dynamic>) Nachlauf.aus(d)];
  }

  Future<List<Verlauf>> verlauf() async {
    final j = await api.objekt('/api/admin/pending-deletions/protokoll?limit=100');
    return [for (final d in (j['eintraege'] is List ? j['eintraege'] as List : const [])) if (d is Map<String, dynamic>) Verlauf.aus(d)];
  }

  Future<void> stoppen(int id) => api.put('/api/admin/pending-deletions/$id/cancel', {});
  Future<void> verlaengern(int id) => api.put('/api/admin/pending-deletions/$id/reactivate', {});
  Future<void> eintragEntfernen(int id) => api.delete('/api/admin/pending-deletions/$id');
  Future<void> sofortLoeschen(int id) => api.post('/api/admin/pending-deletions/$id/sofort', {});
  Future<void> nachlaufJetzt(int id) => api.post('/api/admin/pending-deletions/nachlauf/$id/jetzt', {});

  // Konten und Gruppen
  Future<List<Konto>> konten() async {
    final j = await api.get('/api/admin/users');
    final l = j is Map ? j['results'] : j;
    return [for (final u in (l is List ? l : const [])) if (u is Map<String, dynamic>) Konto.aus(u)];
  }

  Future<List<Gruppe>> gruppen() async {
    final j = await api.get('/api/admin/groups');
    final l = j is Map ? j['results'] : j;
    return [for (final g in (l is List ? l : const [])) if (g is Map<String, dynamic>) Gruppe.aus(g)];
  }

  Future<Gruppe> gruppe(String pk) async => Gruppe.aus(await api.objekt('/api/admin/groups/$pk'));

  Future<void> kontoAnlegen({required String benutzername, required String name, required String email, List<String> gruppen = const []}) =>
      api.post('/api/admin/users', {'username': benutzername, 'name': name, 'email': email, if (gruppen.isNotEmpty) 'groups': gruppen});

  Future<void> kontoAendern(int pk, Map<String, dynamic> k) => api.put('/api/admin/users/$pk', k);
  Future<void> kontoLoeschen(int pk) => api.delete('/api/admin/users/$pk');
  Future<void> gruppeHinzufuegen(String gruppe, int pk) => api.put('/api/admin/groups/$gruppe/add_user', {'pk': pk});
  Future<void> gruppeEntfernen(String gruppe, int pk) => api.put('/api/admin/groups/$gruppe/remove_user', {'pk': pk});
}

/// CSV fuer den Export: Semikolon, mit BOM (Excel oeffnet Umlaute richtig).
/// Notiz und Geburtsdatum gehoeren nie hinein.
String personenCsv(List<Person> personen) {
  String z(String? s) {
    final t = (s ?? '').replaceAll('\r', ' ').replaceAll('\n', ' ');
    return t.contains(';') || t.contains('"') ? '"${t.replaceAll('"', '""')}"' : t;
  }

  final k = StringBuffer('﻿')..writeln('Name;E-Mail;Telefon;Mobil;Wohnungen');
  for (final p in personen) {
    k.writeln([p.name, p.email, p.telefon, p.mobile, p.bezuege.map((b) => '${b.stweg}: ${b.wohnung}').join(', ')].map(z).join(';'));
  }
  return k.toString();
}

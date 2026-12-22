// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:rosenweg_basis/rosenweg_basis.dart';

/// Antwortet wie die Haupt-API, mit erfundenen Daten (keine echten Personen).
/// Fuer Tests, Bildschirmfotos und Entwicklung ohne Server
/// (--dart-define=RW_ATTRAPPE=1).
class Attrappe implements Transport {
  Attrappe({
    this.gruppen = const ['stweg3-ausschuss'],
    this.seiten = const {'wohnungsverwaltung': 'write', 'loeschungen': 'write', 'bewohner-verwaltung': 'write'},
    this.frisch = true,
    this.karte = false,
    this.notiz = true,
  });

  /// Gruppen und Seitenrechte der angemeldeten Person.
  final List<String> gruppen;
  final Map<String, String> seiten;

  /// Frische Konto-Anmeldung (sonst verlangt „Sofort loeschen“ eine neue).
  final bool frisch;

  /// Mit der Karte angemeldet: Zusammenfuehren wartet auf die E-Mail (202).
  final bool karte;
  final bool notiz;

  final anfragen = <({String methode, String pfad, Object? koerper})>[];
  final erzwungen = <String, ApiAntwort>{};

  late final _personen = <Map<String, dynamic>>[
    _p(1, 'Erika Muster', 'erika.muster@example.org', '079 000 00 01', [(3, 'Wohnung 1.1', 'eigentuemer')]),
    _p(2, 'Max Beispiel', 'max.beispiel@example.org', '079 000 00 02', [(3, 'Wohnung 2.1', 'mieter')]),
    _p(3, 'Erika Muster', null, null, [(3, 'Wohnung 3.2', 'eigentuemer')]),
    _p(4, 'Anna Probe', 'anna.probe@example.org', null, [(3, 'Wohnung 1.2', 'eigentuemer')], pruefen: true),
    _p(5, 'Ohne Wohnung', null, null, const []),
  ];

  static Map<String, dynamic> _p(int id, String name, String? mail, String? mobil, List<(int, String, String)> w, {bool pruefen = false}) => {
        'id': id,
        'name': name,
        'email': mail,
        'mobile': mobil,
        'notiz': id == 1 ? 'Nur Sachliches.' : null,
        'review_needed': pruefen,
        'telefone': <Object>[],
        'wohnungen': [for (final x in w) {'wohnung_id': id, 'stweg': x.$1, 'bezeichnung': x.$2, 'rolle': x.$3}],
      };

  /// Vorgemerkte Konto-Loeschungen (Tests duerfen ergaenzen).
  late final loeschungen = <Map<String, dynamic>>[
    {'id': 1, 'email': 'bewohner.alt@example.org', 'name': 'Bruno Alt', 'stweg': 3, 'scheduled_at': DateTime.now().add(const Duration(days: 12)).toIso8601String(), 'cancelled': false, 'reminder_sent': false, 'manuell_pruefen': false},
    {'id': 2, 'email': 'clara.neu@example.org', 'name': 'Clara Neu', 'stweg': 3, 'scheduled_at': DateTime.now().add(const Duration(days: 5)).toIso8601String(), 'cancelled': true, 'reminder_sent': true, 'manuell_pruefen': false},
    {'id': 3, 'email': 'ausschuss.alt@example.org', 'name': 'Dora Ausschuss', 'stweg': 3, 'scheduled_at': DateTime.now().toIso8601String(), 'cancelled': false, 'manuell_pruefen': true, 'grund': 'Konto hat weitere Gruppen'},
  ];

  final _konten = <Map<String, dynamic>>[
    {'pk': 11, 'username': 'erika.muster', 'name': 'Erika Muster', 'email': 'erika.muster@example.org', 'is_active': true, 'groups_obj': [{'pk': 'g1', 'name': 'stweg3-eigentuemer'}]},
    {'pk': 12, 'username': 'max.beispiel', 'name': 'Max Beispiel', 'email': 'max.beispiel@example.org', 'is_active': true, 'groups_obj': [{'pk': 'g2', 'name': 'stweg3-bewohner'}]},
  ];

  Map<String, dynamic> get _ich => {
        'id': 7,
        'username': 'test.person',
        'name': 'Test Person',
        'email': 'test.person@example.org',
        'groups': gruppen,
        'permissions': seiten,
        if (frisch) 'anmeldung': {'stufe': 'konto-frisch'} else 'anmeldung': {'stufe': karte ? 'karte' : 'konto'},
      };

  Map<String, dynamic>? _person(int id) => _personen.where((p) => p['id'] == id).firstOrNull;

  @override
  Future<ApiAntwort> senden(String methode, String pfad, {Object? koerper}) async {
    anfragen.add((methode: methode, pfad: pfad, koerper: koerper));
    final z = erzwungen.remove('$methode $pfad');
    if (z != null) return z;
    final k = koerper is Map ? koerper : const {};
    final teile = pfad.split('?').first.split('/');
    switch ('$methode ${pfad.split('?').first}') {
      case 'GET /api/auth/me':
        return (status: 200, json: {'user': _ich});
      case 'GET /api/personen':
        return (status: 200, json: {'personen': _personen, 'felder': {'notiz': notiz, 'geburtsdatum': false}});
      case 'POST /api/personen':
        _personen.add({..._p(_personen.length + 10, '${k['name']}', '${k['email'] ?? ''}'.isEmpty ? null : '${k['email']}', null, const [])});
        return (status: 201, json: {'ok': true});
      case 'GET /api/personen-dedup/kandidaten':
        return (status: 200, json: {'kandidaten': [
          {'art': 'exakt', 'schlüssel': 'erika muster', 'personen': [_person(1), _person(3)].whereType<Map<String, dynamic>>().toList()},
        ]});
      case 'POST /api/personen/merge':
        if (karte) return (status: 202, json: {'bestaetigung': 'email', 'id': 'kb_1', 'email': 'e…@example.org', 'hinweis': 'Bitte in der E-Mail bestätigen.'});
        _personen.removeWhere((p) => p['id'] == k['merge_id']);
        return (status: 200, json: {'success': true});
      case 'POST /api/objekte/export':
        return (status: 200, json: {'ok': true});
      case 'GET /api/admin/pending-deletions':
        return (status: 200, json: {'deletions': loeschungen});
      case 'GET /api/admin/pending-deletions/nachlauf':
        return (status: 200, json: {'eintraege': [
          {'id': 1, 'email': 'fruehere.person@example.org', 'name': 'Frühere Person', 'stweg': 3, 'bereich': 'anlage', 'offen': ['sip'], 'versuche': 4, 'letzter_fehler': 'sip: Zeitüberschreitung'},
        ]});
      case 'GET /api/admin/pending-deletions/protokoll':
        return (status: 200, json: {'eintraege': [
          {'zeit': DateTime.now().toIso8601String(), 'aktion': 'gestoppt', 'ziel': 'clara.neu@example.org', 'detail': 'Clara Neu · STWEG 3', 'name': 'Test Person'},
        ]});
      case 'GET /api/admin/users':
        return (status: 200, json: {'results': _konten});
      case 'GET /api/admin/groups':
        return (status: 200, json: {'results': [
          {'pk': 'g1', 'name': 'stweg3-eigentuemer'},
          {'pk': 'g2', 'name': 'stweg3-bewohner'},
          {'pk': 'g9', 'name': 'technik'},
        ]});
    }
    // Pfade mit Nummer
    if (teile.length >= 4 && teile[2] == 'personen') {
      final id = int.tryParse(teile[3]) ?? 0;
      if (methode == 'GET' && teile.length == 5 && teile[4] == 'verwendung') {
        final p = _person(id);
        if (p == null) return (status: 404, json: {'error': 'Nicht gefunden'});
        return (status: 200, json: {
          'person': {'id': id, 'name': p['name']},
          'wohnungen': p['wohnungen'],
          'verweise': id == 3 ? [{'text': 'Vollmachten (als Vollmachtgeber)', 'anzahl': 1}] : [],
          'hat_konto': id == 1,
          'geschuetzt': false,
        });
      }
      if (methode == 'PUT' && teile.length == 4) {
        if (id == 2) return (status: 409, json: {'error': 'Diese Person hat ein eigenes Konto'});
        _person(id)?.addAll({for (final e in k.entries) '${e.key}': e.value});
        return (status: 200, json: {'ok': true});
      }
    }
    if (teile.length >= 6 && teile[3] == 'pending-deletions') {
      final id = int.tryParse(teile[4]) ?? 0;
      final l = loeschungen.where((x) => x['id'] == id).firstOrNull;
      if (l != null) {
        switch (teile[5]) {
          case 'cancel':
            l['cancelled'] = true;
          case 'reactivate':
            l['cancelled'] = false;
            l['scheduled_at'] = DateTime.now().add(const Duration(days: 30)).toIso8601String();
          case 'sofort':
            if (!frisch) return (status: 403, json: {'error': 'Bitte neu anmelden', 'reauth': true});
            loeschungen.remove(l);
        }
        return (status: 200, json: {'ok': true});
      }
    }
    if (methode == 'DELETE' && teile.length == 5 && teile[3] == 'pending-deletions') {
      loeschungen.removeWhere((x) => x['id'] == int.tryParse(teile[4]));
      return (status: 200, json: {'ok': true});
    }
    if (methode == 'GET' && teile.length == 5 && teile[3] == 'groups') {
      return (status: 200, json: {'pk': teile[4], 'name': 'stweg3-eigentuemer', 'users': _konten.take(1).toList()});
    }
    if (methode == 'POST' && pfad == '/api/admin/users') {
      return (status: 200, json: {'pk': 99});
    }
    return (status: 404, json: {'error': 'Nicht gefunden: $methode $pfad'});
  }
}

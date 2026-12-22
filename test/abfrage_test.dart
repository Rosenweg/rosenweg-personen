// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter_test/flutter_test.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';
import 'package:rosenweg_personen/abfrage.dart';
import 'package:rosenweg_personen/app.dart';
import 'package:rosenweg_personen/attrappe.dart';

Map<String, dynamic> l(int id, {bool manuell = false, bool gestoppt = false}) =>
    {'id': id, 'email': 'x$id@example.org', 'name': 'Person $id', 'stweg': 3, 'cancelled': gestoppt, 'manuell_pruefen': manuell};

void main() {
  setUpAll(() => Protokoll.nurKonsole = true);
  setUp(() => Benachrichtigung.attrappe = []);

  test('Abfrage: erster Lauf still, neu vorgemerkt, manuell, erledigt; nie ein Name', () async {
    final at = Attrappe();
    final s = RosenwegSitzung(appAngaben, transport: at);
    final k = HintergrundKontext(sitzung: s, speicher: AppSpeicher.imSpeicher(), imHintergrund: true);
    await loeschungAbfrage(k);
    expect(Benachrichtigung.attrappe, isEmpty, reason: 'erster Lauf merkt nur');

    at.loeschungen.add(l(7));
    at.loeschungen.add(l(8, gestoppt: true));
    await loeschungAbfrage(k);
    final b = Benachrichtigung.attrappe!.single;
    expect(b.titel, 'Konto-Löschung vorgemerkt');
    expect(b.text, startsWith('STWEG 3: '));
    expect('${b.titel} ${b.text}', isNot(anyOf(contains('Person 7'), contains('x7@'))));
    expect(b.ziel, 'loeschungen');
    Benachrichtigung.attrappe!.clear();
    await loeschungAbfrage(k);
    expect(Benachrichtigung.attrappe, isEmpty, reason: 'nichts doppelt');

    at.loeschungen.firstWhere((x) => x['id'] == 7)['manuell_pruefen'] = true;
    await loeschungAbfrage(k);
    expect(Benachrichtigung.attrappe!.single.titel, 'Konto-Löschung manuell zu prüfen');
    Benachrichtigung.attrappe!.clear();

    at.loeschungen.removeWhere((x) => x['id'] == 7);
    await loeschungAbfrage(k);
    expect(Benachrichtigung.attrappe, isEmpty);
  });
}

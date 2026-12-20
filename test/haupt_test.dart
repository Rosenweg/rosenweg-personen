// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';
import 'package:rosenweg_personen/app.dart';
import 'package:rosenweg_personen/attrappe.dart';
import 'package:rosenweg_personen/personen.dart';
import 'package:rosenweg_personen/seiten/haupt.dart';

void main() {
  setUpAll(() => Protokoll.nurKonsole = true);

  Future<Attrappe> zeigen(WidgetTester t, {Attrappe? a, Size groesse = const Size(412, 860)}) async {
    t.view.physicalSize = groesse;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    a ??= Attrappe();
    final s = RosenwegSitzung(appAngaben, transport: a);
    await s.starten();
    await t.pumpWidget(RosenwegRahmen(sitzung: s, inhalt: (_) => Haupt(sitzung: s)));
    await t.pumpAndSettle();
    return a;
  }

  int posts(Attrappe a, String teil) => a.anfragen.where((r) => r.methode != 'GET' && r.pfad.contains(teil)).length;

  testWidgets('Handy: vier Bereiche, Personenliste ohne Geburtsdatum', (t) async {
    final a = await zeigen(t);
    expect(find.byType(NavigationBar), findsOneWidget);
    for (final z in ['Personen', 'Dubletten', 'Löschungen', 'Konten']) {
      expect(find.text(z), findsWidgets);
    }
    expect(find.text('Anna Probe'), findsOneWidget);
    expect(find.textContaining('burtsdatum'), findsNothing);
    expect(a.anfragen.any((r) => r.pfad == '/api/personen'), isTrue);
  });

  testWidgets('Ohne Recht wohnungsverwaltung kommt niemand hinein', (t) async {
    final a = await zeigen(t, a: Attrappe(gruppen: ['stweg3-eigentuemer'], seiten: const {}));
    expect(find.text('Keine Berechtigung'), findsOneWidget);
    expect(a.anfragen.any((r) => r.pfad == '/api/personen'), isFalse);
  });

  testWidgets('Nur Lesen: keine Dubletten, kein Neu-Knopf', (t) async {
    await zeigen(t, a: Attrappe(seiten: const {'wohnungsverwaltung': 'read'}));
    expect(find.text('Dubletten'), findsNothing);
    expect(find.text('Löschungen'), findsNothing);
    expect(find.text('Neu'), findsNothing);
  });

  test('Zwei Stufen: Ausschuss/Verwaltung blau, Technik/Praesident/Admin gruen', () {
    expect(appAngaben.gruppe, RosenwegGruppe.verwaltung);
    expect(appAngaben.farbGruppen, {RosenwegGruppe.technik});
    final technik = Rechte.ausAuthMe({'groups': ['technik'], 'permissions': {'wohnungsverwaltung': 'write'}});
    expect(gruppeAusRechten(appAngaben, technik), RosenwegGruppe.technik);
    final admin = Rechte.ausAuthMe({'groups': ['stweg3-verwaltung'], 'role': 'admin'});
    expect(gruppeAusRechten(appAngaben, admin), RosenwegGruppe.technik);
    final ausschuss = Rechte.ausAuthMe({'groups': ['stweg3-ausschuss'], 'permissions': {'wohnungsverwaltung': 'write'}});
    expect(gruppeAusRechten(appAngaben, ausschuss), RosenwegGruppe.verwaltung);
  });

  testWidgets('Person aendern: Notiz sichtbar, Schutzregel (409) verstaendlich erklaert', (t) async {
    final a = await zeigen(t, groesse: const Size(412, 2000));
    await t.tap(find.text('Max Beispiel'));
    await t.pumpAndSettle();
    expect(find.textContaining('Notiz'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextFormField, 'Telefon'), '044 000 00 00');
    await t.tap(find.text('Speichern'));
    await t.pumpAndSettle();
    expect(find.textContaining('Bitte die Technik fragen'), findsWidgets);
    final put = a.anfragen.firstWhere((r) => r.methode == 'PUT');
    expect((put.koerper as Map).containsKey('geburtsdatum'), isFalse);
  });

  testWidgets('Verwaltung sieht die Notiz nicht', (t) async {
    await zeigen(t, a: Attrappe(gruppen: ['stweg3-verwaltung'], notiz: false));
    await t.tap(find.text('Anna Probe'));
    await t.pumpAndSettle();
    expect(find.textContaining('Notiz'), findsNothing);
  });

  testWidgets('Zusammenfuehren: Vorschau, Rueckfrage, Merge', (t) async {
    final a = await zeigen(t, groesse: const Size(412, 1400));
    await t.tap(find.text('Dubletten').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Erika Muster  ·  Erika Muster'));
    await t.pumpAndSettle();
    expect(find.text('Personen zusammenführen'), findsOneWidget);
    expect(find.textContaining('Vollmachten'), findsWidgets);
    await t.tap(find.textContaining('Zusammenführen zu'));
    await t.pumpAndSettle();
    expect(find.text('Zusammenführen?'), findsOneWidget);
    await t.tap(find.text('Zusammenführen').last);
    await t.pumpAndSettle();
    expect(posts(a, '/merge'), 1);
    final m = a.anfragen.firstWhere((r) => r.pfad.endsWith('/merge')).koerper as Map;
    expect(m['keep_id'], 1);
    expect(m['merge_id'], 3);
  });

  testWidgets('Mit der Karte wartet das Zusammenfuehren auf die E-Mail', (t) async {
    await zeigen(t, a: Attrappe(karte: true), groesse: const Size(412, 1400));
    await t.tap(find.text('Dubletten').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Erika Muster  ·  Erika Muster'));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Zusammenführen zu'));
    await t.pumpAndSettle();
    await t.tap(find.text('Zusammenführen').last);
    await t.pumpAndSettle();
    expect(find.text('Bestätigung per E-Mail nötig'), findsOneWidget);
  });

  testWidgets('Löschungen: vorgemerkt, manuell zu prüfen, Anlage; Ausschuss stoppt, entfernt nicht', (t) async {
    final a = await zeigen(t, groesse: const Size(412, 2200));
    await t.tap(find.text('Löschungen').last);
    await t.pumpAndSettle();
    expect(find.text('Bruno Alt'), findsOneWidget);
    expect(find.textContaining('Manuell zu prüfen (1)'), findsOneWidget);
    expect(find.text('Dora Ausschuss'), findsOneWidget);
    expect(find.textContaining('Anlage erneut bereinigen'), findsOneWidget);
    await t.tap(find.byType(PopupMenuButton<String>).first);
    await t.pumpAndSettle();
    expect(find.text('Eintrag entfernen'), findsNothing);
    expect(find.text('Sofort löschen …'), findsNothing);
    await t.tap(find.text('Löschung stoppen'));
    await t.pumpAndSettle();
    await t.tap(find.text('Stoppen').last);
    await t.pumpAndSettle();
    expect(a.anfragen.any((r) => r.methode == 'PUT' && r.pfad.endsWith('/1/cancel')), isTrue);
  });

  testWidgets('Sofort loeschen: nur Technik, mit Rueckfrage', (t) async {
    final a = await zeigen(t, a: Attrappe(gruppen: ['technik']));
    await t.tap(find.text('Löschungen').last);
    await t.pumpAndSettle();
    await t.tap(find.byType(PopupMenuButton<String>).first);
    await t.pumpAndSettle();
    expect(find.text('Eintrag entfernen'), findsOneWidget);
    await t.tap(find.text('Sofort löschen …'));
    await t.pumpAndSettle();
    expect(find.textContaining('neu mit deinem Rosenweg-Konto'), findsOneWidget);
    await t.tap(find.text('Sofort löschen').last);
    await t.pumpAndSettle();
    expect(a.anfragen.any((r) => r.methode == 'POST' && r.pfad.endsWith('/1/sofort')), isTrue);
  });

  testWidgets('Konten: Bewohner und Gruppen', (t) async {
    await zeigen(t);
    await t.tap(find.text('Konten').last);
    await t.pumpAndSettle();
    expect(find.text('Max Beispiel'), findsOneWidget);
    await t.tap(find.text('Gruppen'));
    await t.pumpAndSettle();
    expect(find.text('stweg3-eigentuemer'), findsOneWidget);
    expect(find.text('technik'), findsNothing); // Ausschuss: nur Bewohner/Eigentuemer
  });

  testWidgets('Desktop: Leiste links', (t) async {
    await zeigen(t, groesse: const Size(1280, 800));
    expect(find.byType(NavigationRail), findsOneWidget);
  });

  test('CSV: ohne Notiz, mit Anfuehrungszeichen', () {
    const p = Person(id: 1, name: 'A; B', email: 'a@example.org', notiz: 'geheim');
    final csv = personenCsv([p]);
    expect(csv, contains('"A; B"'));
    expect(csv, isNot(contains('geheim')));
    expect(csv.startsWith('﻿'), isTrue);
  });

  test('Kennung, Ordner und Logo passen zusammen', () {
    expect(appAngaben.kennung, matches(RegExp(r'^ch\.rosenweg4303\.[a-z][a-z0-9]*$')));
    expect(File('assets/logo/${appAngaben.ordner}-512.png').existsSync(), isTrue);
    expect(File('assets/logo/${appAngaben.ordner}-klein.png').existsSync(), isTrue);
  });
}

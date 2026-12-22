// SPDX-License-Identifier: GPL-3.0-or-later
/// Abfrage fuer Benachrichtigungen: Konto-Loeschungen (GET
/// /api/admin/pending-deletions) – ein Konto ist neu zur Loeschung vorgemerkt
/// oder steht neu unter „Manuell zu prüfen“ (Entscheid Stefan 22.12.2026).
///
/// Android: sofort nach einer Push-Meldung des Servers (FCM, sonst eigene
/// Verbindung; main.dart, `art: loeschung`) und etwa alle 15 Minuten im
/// Hintergrund; iOS wann iOS will; am Computer solange die App laeuft.
///
/// Auf dem Geraet merkt sich die App nur Nummer und Zustand der Vormerkung,
/// keine Personendaten; auch die Benachrichtigung nennt keinen Namen.
library;

import 'package:rosenweg_basis/rosenweg_basis.dart';

import 'personen.dart';

/// Schluessel der gemerkten Liste ([Neuigkeiten]).
const loeschungenSchluessel = 'loeschungen';

/// Android-Kanal der Benachrichtigungen.
const loeschungKanal = 'loeschung';

int benachrichtigungFuer(int id) => Benachrichtigung.idFuer('loeschung-$id');

String _zustand(Loeschung l) => l.manuell ? 'manuell' : 'vorgemerkt';

String titelFuer(Loeschung l) => l.manuell ? 'Konto-Löschung manuell zu prüfen' : 'Konto-Löschung vorgemerkt';

String textFuer(Loeschung l) {
  final wo = l.stweg == null ? '' : 'STWEG ${l.stweg}: ';
  return l.manuell
      ? '${wo}Ein Konto wird nicht von selbst gelöscht. In Rosenweg Personen ansehen.'
      : '${wo}Ein Konto wird in 30 Tagen gelöscht. In Rosenweg Personen ansehen oder stoppen.';
}

/// Die Abfrage im Hintergrund (main.dart). Ohne das Recht `loeschungen`
/// antwortet der Server mit 403 – dann gibt es nichts zu melden.
Future<void> loeschungAbfrage(HintergrundKontext k) async =>
    loeschungenZeigen(k.speicher, await PersonenApi(k.sitzung.api).loeschungen());

/// Vergleicht die offenen Vormerkungen mit dem gemerkten Stand in [speicher]:
/// neu vorgemerkt oder neu „manuell zu prüfen“ → Benachrichtigung; erledigt
/// (geloescht, gestoppt) → sie verschwindet. Beim allerersten Lauf merkt sie
/// sich nur den Stand.
Future<void> loeschungenZeigen(AppSpeicher speicher, List<Loeschung> liste) async {
  final offen = [for (final l in liste) if (!l.gestoppt) l];
  final vorher = await speicher.lesen('neuigkeiten:$loeschungenSchluessel');
  final bekannt = vorher is Map ? {for (final e in vorher.keys) '$e'} : const <String>{};
  final neu = await Neuigkeiten(speicher, loeschungenSchluessel).vergleichen({for (final l in offen) '${l.id}': _zustand(l)});
  for (final l in offen) {
    if (!neu.contains('${l.id}')) continue;
    await Benachrichtigung.zeigen(id: benachrichtigungFuer(l.id), titel: titelFuer(l), text: textFuer(l), ziel: 'loeschungen', kanal: loeschungKanal);
  }
  final jetzt = {for (final l in offen) '${l.id}'};
  for (final s in bekannt.difference(jetzt)) {
    final id = int.tryParse(s);
    if (id != null) await Benachrichtigung.entfernen(benachrichtigungFuer(id));
  }
}

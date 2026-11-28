<p align="center"><img src="assets/logo/rosenweg-personen-512.png" width="96" alt="Logo"></p>
<h1 align="center">Rosenweg Personen</h1>
<p align="center">Personen deiner STWEG pflegen, Dubletten zusammenführen, Konto-Löschungen begleiten, Bewohner und Gruppen verwalten.</p>
<p align="center"><a href="docs/anleitung.md">Anleitung</a> · <a href="https://www.rosenweg4303.ch/apps">Herunterladen</a></p>

## Was die App kann

Für Ausschuss, Verwaltung, Technik und Präsident (Seitenrecht `wohnungsverwaltung`; wer es
nicht hat, kommt nicht hinein). **Immer blau**, auch für Technik und Präsident: Symbol, Logo
und Farbe wechseln nie.

- **Personen:** Liste und Suche, anlegen, ändern (gilt für alle Wohnungen der Person), Export
  als CSV (nur Technik/Präsident, Ausschuss und Verwaltung, mit Protokoll). Das Geburtsdatum
  kennt die App nicht; die Notiz sehen nur Ausschuss und Technik/Präsident.
- **Dubletten:** Vorschläge der API, Vorschau „wo wird die Person verwendet“, Zusammenführen
  mit Rückfrage und Protokoll. Mit der Karte bestätigt man zusätzlich per E-Mail.
- **Löschungen:** 30 Tage Frist, Erinnerung am Tag 23; stoppen und Timer verlängern (auch
  Ausschuss/Verwaltung der eigenen STWEG), Eintrag entfernen nur Technik, **Sofort löschen**
  nur Technik/Präsident nach frischer Anmeldung mit dem Konto (die App löst sie aus, nie mit
  der Karte). „Manuell zu prüfen“, „Anlage erneut bereinigen“, Verlauf.
- **Konten:** Bewohner und Gruppen (aus Objekte hierher gezogen).
- Keine Personendaten werden auf dem Gerät gespeichert. Nicht im Katalog der geteilten
  Telefone, nicht auf den Stationen.

Angelegt mit `werkzeug/neue-app.sh` aus der App-Vorlage von
[rosenweg-basis](https://github.com/Rosenweg/rosenweg-basis). Anmeldung, API,
Gerüst, Updater und Logo kommen aus der Basis; hier steht nur, was diese App
eigen macht.

## Läuft auf

| Plattform | Datei | Grenzen |
|---|---|---|
| Linux (Debian 13, Stationen und eigene Rechner) | `rosenweg-personen_<version>_amd64.deb` | Stationen bekommen das Paket vom PXE-Server (os-stationen), dort ist der Updater aus |
| Android 8 und neuer | `rosenweg-personen-<version>.apk` (Rosenweg-Schlüssel) | auf geteilten Telefonen meldet Rosenweg Gerät an und ab |
| Windows 10/11 | `Rosenweg-Personen-<version>-Setup.exe` | unsigniert, solange kein Code-Signing-Zertifikat da ist (SmartScreen fragt einmal) |
| macOS 11 und neuer | `Rosenweg-Personen-<version>.dmg` | ohne Apple Developer ID ad hoc signiert (Gatekeeper fragt beim ersten Start) |
| iOS/iPadOS | – | baut in CI ohne Signatur, verteilt wird erst mit dem Apple Developer Program |

Herunterladen: [www.rosenweg4303.ch/apps](https://www.rosenweg4303.ch/apps).

## Bedienung

Siehe [docs/anleitung.md](docs/anleitung.md).

## Entwickeln

```sh
# rosenweg-basis daneben auschecken, dann lokal gegen sie bauen:
printf 'dependency_overrides:\n  rosenweg_basis:\n    path: ../rosenweg-basis\n' > pubspec_overrides.yaml
flutter pub get
flutter run -d macos                       # oder linux, windows, ein Handy
flutter run -d macos --dart-define=RW_ATTRAPPE=1   # ohne Server, mit Vorführdaten (lib/attrappe.dart)
flutter analyze && flutter test
RW_FOTO=$HOME/Downloads flutter test test/bildschirmfoto_test.dart   # Bildschirmfotos
```

Vor dem Commit `pubspec_overrides.yaml` entfernen und `flutter pub get` laufen lassen –
`pubspec.lock` darf nicht auf `../rosenweg-basis` zeigen (die CI bricht sonst ab).

| Ordner | Inhalt |
|---|---|
| `lib/app.dart` | `RosenwegApp`: Kennung `ch.rosenweg4303.personen`, Name, Logo |
| `lib/seiten/` | die Seiten der App (`RosenwegGeruest`: Handy unten, Desktop links) |
| `lib/attrappe.dart` | Vorführdaten statt der API (Tests, Bildschirmfotos) |
| `assets/logo/` | Logo aus dem Baukasten der Basis: `sh assets/logo/erzeugen.sh ../rosenweg-basis` |
| `linux/paket/` | Debian-Paket (`bauen.sh`, im Bau-Container `im-container.sh`), `paket.conf` = Vorlage für os-stationen |
| `macos/installer/` | DMG (`bauen.sh`) |
| `windows/installer/` | Inno-Setup-Installer |
| `.github/workflows/` | `app.yml` (Bau, Release) und `apps.yml` (an /apps) – die Arbeit macht rosenweg-basis |

## Veröffentlichen

1. Version in `pubspec.yaml` erhöhen (`version: x.y.z+n`, Baunummer immer mit).
2. Pull Request, CI grün (Linux und Android), Merge auf main.
3. Die CI baut alle fünf Plattformen, legt das Release `vx.y.z` an und schickt
   APK, `.deb`, DMG und Installer an `/apps`. Ohne neue Version passiert nach dem
   Merge nur die CI.
4. Stationen: keine. Personen gehört nicht auf die Stationen (`stationen_seite` bleibt leer,
   `linux/paket/paket.conf` wird nicht nach os-stationen kopiert).

## Lizenz

GPL-3.0-or-later, siehe [LICENSE](LICENSE). Logo-Zeichen: siehe rosenweg-basis
`werkzeug/logo/zeichen/LIZENZEN.md`.

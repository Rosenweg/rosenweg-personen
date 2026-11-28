// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/painting.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

/// Angaben der App fuer rosenweg_basis.
///
/// kennung = applicationId (Android) = Bundle-ID (iOS/macOS) = GTK-ID (Linux)
/// = Schema des Ruecksprungs (ch.rosenweg4303.personen:/anmeldung, in Authentik
/// bei rosenweg-apps eintragen) = Paket im App-Katalog (/apps, Updater).
const appAngaben = RosenwegApp(
  kennung: 'ch.rosenweg4303.personen',
  name: 'Rosenweg Personen',
  ordner: 'rosenweg-personen',
  beschreibung: 'Personen deiner STWEG pflegen, Dubletten zusammenführen, Konto-Löschungen begleiten, Bewohner und Gruppen verwalten.',
  quelle: 'https://github.com/Rosenweg/rosenweg-personen',
  logo: AssetImage('assets/logo/rosenweg-personen-512.png'),
  // Immer blau (Entscheid Stefan 28.11.2026): Symbol, Thema und Anmeldeschirm
  // bleiben fuer alle blau, auch fuer Technik und Praesident. Es gibt kein
  // farbGruppen und kein Umschalten (docs/gruppenfarbe.md der Basis: ohne
  // farbGruppen bleibt es bei der Mindestfarbe). Wer das Recht
  // `wohnungsverwaltung` nicht hat, kommt nicht hinein.
  gruppe: RosenwegGruppe.verwaltung,
  farbGruppen: {},
);

/// --dart-define=RW_ATTRAPPE=1: ohne Anmeldung und ohne Server, mit
/// erfundenen Vorfuehrdaten (Entwicklung, Bildschirmfotos, Tests).
const attrappe = bool.fromEnvironment('RW_ATTRAPPE');

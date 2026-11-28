// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:rosenweg_basis/rosenweg_basis.dart';

import 'personen.dart';

/// Was die angemeldete Person in Rosenweg Personen darf. Die API entscheidet
/// immer selbst (und sagt es mit einem ganzen Satz); die App zeigt nur an,
/// was sie anbieten kann, und fragt vorher, wo es heikel wird.
extension Befugnis on RosenwegRechte {
  Rechte? get _r => stand;

  /// Technik oder Praesident.
  bool get technikOderPraesident => _r?.alles ?? false;

  /// Nur Technik („Eintrag entfernen“).
  bool get nurTechnik => _r?.inGruppe('technik') ?? false;

  /// Ohne dieses Recht kommt niemand in die App.
  bool get zugang => darf(rechtPersonen);

  bool get personenSchreiben => darf(rechtPersonen, Zugriff.schreiben);

  /// Export: Technik/Praesident sowie Ausschuss und Verwaltung (API prueft die STWEG).
  bool get exportErlaubt {
    final r = _r;
    return r != null && (r.alles || r.gruppen.any(istAusschussOderVerwaltung));
  }

  bool get loeschungenSehen => darf(rechtLoeschungen);
  bool get loeschungenAendern => darf(rechtLoeschungen, Zugriff.schreiben);
  bool get kontenSehen => darf(rechtKonten);
  bool get kontenAendern => darf(rechtKonten, Zugriff.schreiben);
}

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-967 : « DATE Mai 2026 » n'est pas une personne, et un prénom derrière
/// « NOM ÉTIQUETTE » n'est plus masqué à moitié. Données synthétiques.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  const etiquettes = [
    'DATE',
    'OBJET',
    'VISITE',
    'SORTIE',
    'ADMISSION',
    'RÉUNION'
  ];
  const mois = ['Janvier', 'Mars', 'Avril', 'Mai'];

  test('étiquette + mois + année : 0 / 24 masqué', () async {
    for (final e in etiquettes) {
      for (final m in mois) {
        final texte = '$e $m 2026';
        expect(await masque(texte), texte);
      }
    }
  });

  test('espaces insécables : même lecture', () async {
    for (final b in ['\u00A0', '\u202F']) {
      final texte = 'DATE${b}Mai${b}2026';
      expect(await masque(texte), texte);
    }
  });

  test('ce qui désigne une personne reste masqué', () async {
    for (final (texte, attendu) in [
      ('PATIENTE Mai', 'PATIENTE [NOM_1]'),
      ('PATIENTE Mai 2026', 'PATIENTE [NOM_1] 2026'),
      ('USAGER Avril 1950', 'USAGER [NOM_1] 1950'),
      ('ALLARD DATE Avril', '[NOM_1] DATE [NOM_2]'),
      ('ALLARD DATE Mai 2026', '[NOM_1] DATE [NOM_2] 2026'),
      ('ALLARD Mai 1950', '[NOM_1] 1950'),
      ('DATE Mai', 'DATE [NOM_1]'),
      ('DATE Mai 26', 'DATE [NOM_1] 26'),
      ('DATE Mai 20261', 'DATE [NOM_1] 20261'),
      ('DATE Pascal 2026', '[NOM_1] 2026'),
    ]) {
      expect(await masque(texte), attendu, reason: texte);
    }
  });

  test('le prénom n\'est plus masqué à moitié', () async {
    for (final (texte, attendu) in [
      ('ALLARD ALLERGIES Solène2', '[NOM_1] ALLERGIES [NOM_2]'),
      ('ALLARD ALLERGIES Solène’s', '[NOM_1] ALLERGIES [NOM_2]’s'),
    ]) {
      expect(await masque(texte), attendu, reason: texte);
    }
  });
}

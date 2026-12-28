import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1576 : « Numéro étranger » annonce un numéro de titre de séjour. Chemin
/// mesuré : `Ecluse.redact`. Numéros inventés.
void main() {
  const libelles = [
    'Numéro étranger', 'numéro étranger', 'NUMÉRO ÉTRANGER', //
    'Numero etranger', 'N° étranger', 'N°étranger', 'Numéro d’étranger',
    "Numéro d'étranger", 'Numéro\u00a0étranger', 'numero_etranger',
  ];
  const valeurs = [
    '4821735906',
    'KQ4821735',
    '482 173 5906',
    '566 506 1976', // finit comme une année : pas un montant ici
  ];
  const tournures = [
    ('', ' : ', ''),
    ('', ' ', '.'),
    ('Merci de noter : ', ' ', '.'),
    ('Son ', ' est le ', '.'),
  ];

  test('le numéro est masqué et restauré', () async {
    for (final l in libelles) {
      for (final v in valeurs) {
        for (final (avant, lien, apres) in tournures) {
          final texte = '$avant$l$lien$v$apres';
          final r = await Ecluse.redact(texte);
          expect(r.maskedText, '$avant$l$lien[PIECE_IDENTITE_1]$apres',
              reason: texte);
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        }
      }
    }
  });

  test('sens courant et valeurs qui ne sont pas un numéro : inchangés',
      () async {
    for (final texte in [
      'Appel d’un numéro étranger vers 14 h, sans message.',
      'Le numéro étranger 2024 2025 de la revue est paru.',
      'Numéro étranger : à demander à la famille.',
      'Numéro étranger reçu le 12/03/2026.',
      'Numéro étrangement long : voir avec le standard.',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });
}

import 'package:ecluse_reid/ecluse_reid.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// P2-461 : le contrôle des occurrences d'un jeton de date appelait
/// `Ecluse.restore` une fois par jeton, sur tout le texte (sonde de #795,
/// 3e passage : 1 000 dates sur 1 Mio, 74 s pour proposer, 49 s pour
/// appliquer). Le coût doit croître linéairement avec le nombre de jetons.
/// Tout est synthétique ; le texte grandit avec le nombre de dates (environ
/// 1 Kio par date, comme la sonde), c'est le cas qui rendait le coût
/// quadratique.
const ReferenceDate _ref = (2026, 12, 8);

RedactResult _resultat(int n) {
  final tampon = StringBuffer();
  final table = <String, String>{};
  const remplissage = 'Observation du service, sans identité, à suivre. ';
  for (var i = 1; i <= n; i++) {
    final jour = (i % 28 + 1).toString().padLeft(2, '0');
    final mois = (i % 12 + 1).toString().padLeft(2, '0');
    final annee = 1940 + i % 50;
    table['[DATE_NAISSANCE_$i]'] = '$jour/$mois/$annee';
    tampon.write('Dossier $i : née le [DATE_NAISSANCE_$i]. ');
    for (var k = 0; k < 20; k++) {
      tampon.write(remplissage);
    }
  }
  return RedactResult(
    maskedText: tampon.toString(),
    mapping: TableDeCorrespondance.depuis(table),
    entities: const [],
  );
}

void main() {
  test('proposer : coût linéaire en nombre de jetons de date', () async {
    final resultats = {
      for (final n in [250, 1000]) n: _resultat(n)
    };
    await expectCroissanceLineaire((n) {
      proposerGeneralisationsDates(resultats[n]!, reference: _ref);
    }, n: 250, raison: 'proposerGeneralisationsDates');
  });

  test('appliquer : coût linéaire en nombre de jetons de date', () async {
    final resultats = {
      for (final n in [250, 1000]) n: _resultat(n)
    };
    final choix = {
      for (final e in resultats.entries)
        e.key: [
          for (final s in proposerGeneralisationsDates(e.value, reference: _ref)
              .suggestions)
            ChoixDate(s, PalierDate.annee),
        ],
    };
    expect(choix[1000], hasLength(1000));
    await expectCroissanceLineaire((n) {
      appliquerGeneralisationsDates(resultats[n]!, choix[n]!, reference: _ref);
    }, n: 250, raison: 'appliquerGeneralisationsDates');
  });

  test('résultat inchangé : 1 000 dates proposées, appliquées, aucune restante',
      () {
    final r = _resultat(1000);
    final p = proposerGeneralisationsDates(r, reference: _ref);
    expect(p.refusees, isEmpty);
    expect(p.suggestions, hasLength(1000));
    final sortie = appliquerGeneralisationsDates(
        r, [for (final s in p.suggestions) ChoixDate(s, PalierDate.annee)],
        reference: _ref);
    expect(sortie.maskedText, isNot(contains('DATE_NAISSANCE')));
  });

  test('« le » devant le jeton réécrit avec lui, même après un long texte', () {
    const lettreAstrale = '\u{1D400}'; // lettre hors plan de base
    final r = RedactResult(
      maskedText: '${'x' * 50000} Née le [DATE_NAISSANCE_1]. '
          '${lettreAstrale}le [DATE_NAISSANCE_2].',
      mapping: TableDeCorrespondance.depuis({
        '[DATE_NAISSANCE_1]': '14/03/1958',
        '[DATE_NAISSANCE_2]': '02/05/1960'
      }),
      entities: const [],
    );
    final p = proposerGeneralisationsDates(r, reference: _ref);
    final sortie = appliquerGeneralisationsDates(
        r, [for (final s in p.suggestions) ChoixDate(s, PalierDate.annee)],
        reference: _ref);
    expect(
        sortie.maskedText, endsWith('Née en 1958. ${lettreAstrale}le 1960.'));
  });
}

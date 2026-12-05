import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-397 (décision 58, mesure P2-395) : un FINESS groupé sans libellé qui
/// suit une date en chiffres ne laisse plus aucun de ses chiffres en clair
/// dans ce que reçoit le LLM (`Ecluse.redact`). Textes et identifiants
/// synthétiques (clés calculées).

Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  const familles = <String, String>{
    'RPPS gagnant, 3-3-3': 'Établissement 08.05.2026 427 289 418 noté.',
    'téléphone gagnant, 2-3-3-1': 'Établissement 09/04/2019 47 058 333 7 noté.',
    'RPPS sans le jour': 'Établissement 16.07.2023\n21 191 505 3 noté.',
    'insécable': 'Établissement 05.06.2019 20 725 812 0 noté.',
    'tabulation': 'Établissement 09/04/2019\t47 058 333 7 noté.',
  };

  for (final f in familles.entries) {
    test('aucun chiffre du FINESS en clair : ${f.key}', () async {
      final m = await masque(f.value);
      // Les groupes de 3 chiffres de l'identifiant ne doivent plus apparaître
      // (la date, elle, peut rester : 2019 n'est pas un groupe de 3).
      expect(m.replaceAll(RegExp(r'\d{4}'), '').contains(RegExp(r'\d{3}')),
          isFalse,
          reason: m);
      expect(m, contains('[FINESS_1]'));
    });
  }

  test('le texte est restauré à l\'octet près', () async {
    for (final t in familles.values) {
      final r = await Ecluse.redact(t);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }
  });

  test('voisins : nom, établissement et code postal restent masqués', () async {
    final m = await masque(
        'Mme Hélène Garcia, Établissement 08.05.2026 427 289 418 noté, '
        '25000 Besançon.');
    expect(m, isNot(contains('Garcia')));
    expect(m, isNot(contains('Hélène')));
    expect(m, isNot(contains('25000')));
    expect(m, isNot(contains('289')));
  });

  test('témoin : une date seule n\'est pas masquée en plus', () async {
    final m = await masque('Rendez-vous le 12/03/2024 pour 150 patients.');
    expect(m, 'Rendez-vous le 12/03/2024 pour 150 patients.');
  });
}

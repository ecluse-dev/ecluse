import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1636 (mesure P2-1627) : derrière « RPPS », un numéro à clé fausse coupé
/// par un saut de ligne après 3 ou après 8 chiffres partait en clair, comme un
/// numéro coupé avant cinq chiffres suivis d'un mot-outil (« à jour »).
/// Numéros fabriqués, à clé volontairement fausse.
void main() {
  Future<String> sansJetons(String t) async {
    final r = await Ecluse.redact(t);
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
    return r.maskedText.replaceAll(RegExp(r'\[[A-Z]+_\d+\]'), '');
  }

  const masques = [
    'RPPS 100\n00000001 à jour.',
    'RPPS 10000000\n001 à jour.',
    'n° RPPS : 100\n00000001.',
    'RPPS 100000\n00001 à jour.',
    'RPPS 100000\n00001 est actif.',
    'RPPS 100000\n00001 a changé.',
    'RPPS 100000\n00001 et suite.',
    'RPPS 100000\r\n00001 à jour.',
    'RPPS 100000\n\n00001 à jour.',
    'RPPS100000 00001 à jour.',
  ];
  for (final t in masques) {
    test('masqué : ${t.replaceAll('\n', '⏎').replaceAll('\r', '')}', () async {
      final reste = await sansJetons(t);
      expect(reste.replaceAll('n°', ''), isNot(matches(RegExp('[0-9]'))));
    });
  }

  test('un nom derrière cinq chiffres reste masqué, toutes casses', () async {
    for (final nom in [
      'Zelgof',
      'ZELGOF',
      'zelgof',
      'martin',
      'jean zelgof',
      'jean Zelgof',
      'Sophie Lambert',
    ]) {
      final reste = await sansJetons('RPPS 100000\n00001 $nom.');
      expect(reste.toLowerCase(),
          isNot(contains(nom.split(' ').last.toLowerCase())),
          reason: 'forme ${nom.length} caractères');
    }
  });

  test('un nombre d’un autre objet reste lisible', () async {
    for (final t in [
      'RPPS : 1000000\n12 patients',
      'RPPS : 12345678\n12 patients',
      'RPPS 100\n0000001 à jour.',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, t);
    }
  });

  // Sonde de la PR : une borne élargie avalait le groupe écrit après le numéro.
  test('un groupe de chiffres après la seconde moitié', () async {
    for (final suite in [
      '10000\n000001 06 39 98 00 00',
      '100000\n00001 101 patients',
      '1000\n0000001 2 sites',
      '1000000\n0001 - 2026',
      '100000\n00001 12 03 1950',
      '100000\n00001 25 lits',
      '100000\n00001 14 h',
      '100\n00000001 06 39 98 00 00',
      '10000000\n001 101 patients',
    ]) {
      final r = await Ecluse.redact('RPPS : $suite');
      expect(r.maskedText, startsWith('RPPS : [RPPS_1]'), reason: suite);
    }
  });
}

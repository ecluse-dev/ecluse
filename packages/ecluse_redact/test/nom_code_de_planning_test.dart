import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1531 : « Nom Prénom⇥Matin » — le code horaire ne part plus avec le nom.
/// Noms inventés.
void main() {
  for (final code in ['Matin', 'Soir', 'Nuit', 'Repos', 'M1', 'Formation']) {
    for (final nom in ['Quorvaux Julie', 'QUORVAUX Julie', 'Julie Quorvaux']) {
      test('« $nom⇥$code » : nom masqué, code lisible', () async {
        final r = await Ecluse.redact('Agent\tLundi\n$nom\t$code');
        expect(r.maskedText, endsWith('\t$code'), reason: r.maskedText);
        expect(r.maskedText, isNot(contains('Quorvaux')));
        expect(r.maskedText, isNot(contains('QUORVAUX')));
      });
    }
  }

  test('positions : le nom s’arrête avant la tabulation', () async {
    final r = await Ecluse.redact('Quorvaux Julie\tMatin');
    final nom = r.entities.single;
    expect((nom.start, nom.end), (0, 'Quorvaux Julie'.length));
  });

  for (final (texte, secrets) in [
    ('Quorvaux\tJulie\tMatin', ['Quorvaux', 'Julie']),
    ('Julie\tQuorvaux\tNuit', ['Julie', 'Quorvaux']),
    ('Quorvaux Julie\tDurand', ['Quorvaux', 'Julie', 'Durand']),
    ('Brenholec Sandrine\tMartin Paul', ['Brenholec', 'Martin', 'Paul']),
  ]) {
    test('reste masqué : ${texte.replaceAll('\t', '⇥')}', () async {
      final r = await Ecluse.redact(texte);
      for (final s in secrets) {
        expect(r.maskedText, isNot(contains(s)), reason: r.maskedText);
      }
    });
  }

  test('« N. » est une initiale, pas un code : elle reste masquée', () async {
    final r = await Ecluse.redact('Mme Quorvaux\tN. Brenholec');
    expect(r.maskedText, isNot(contains('N.')), reason: r.maskedText);
  });
}

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1532 : « A92734⇥Soir » n'est pas un code postal et sa commune. Noms et
/// matricules inventés.
void main() {
  for (final code in ['Matin', 'Soir', 'Nuit', 'Repos', 'Formation', 'M1']) {
    test('code « $code » lisible après un matricule à lettre', () async {
      final r = await Ecluse.redact('Agent\tMatricule\tLundi\tMardi\n'
          'Quelpra Emma\tA92734\t$code\t$code\n'
          'Vorbalin Paul\tA11203\t$code\t$code\n');
      expect(r.maskedText.split('\n')[1], endsWith('\t$code\t$code'),
          reason: r.maskedText);
      expect(r.maskedText, isNot(contains('92734')));
      expect(r.maskedText, isNot(contains('11203')));
    });
  }

  test('matricule tout en chiffres sous « Matricule » : masqué, code lisible',
      () async {
    final r = await Ecluse.redact(
        'Agent\tMatricule\tLundi\nQuelpra Emma\t92734\tSoir\n');
    expect(r.maskedText, contains('\tSoir'), reason: r.maskedText);
    expect(r.maskedText, isNot(contains('92734')));
  });

  for (final (texte, secrets) in [
    ('Code postal\tVille\n39100\tDole\n', ['39100', 'Dole']),
    ('Zorvanec Julie\t39100\tDole', ['39100', 'Dole']),
    ('CP39100\tDole', ['39100', 'Dole']),
    ('Matricule\tVille\nA25000\tBesançon\n', ['25000', 'Besançon']),
    ('Matricule\tVille\n39100\tDole\n', ['39100', 'Dole']),
    ('Réf A92734 Soir', ['92734']),
    // Un mot hors de la liste des codes peut être un patronyme.
    ('A92734\tDurand', ['92734', 'Durand']),
    ('Matricule\tNom\n12345\tKervadec\n', ['12345', 'Kervadec']),
  ]) {
    test('reste masqué : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      for (final s in secrets) {
        expect(r.maskedText, isNot(contains(s)), reason: r.maskedText);
      }
    });
  }

  test('« A92734⇥N. Brenholec » : une initiale n’est pas un code', () async {
    final r = await Ecluse.redact('A92734\tN. Brenholec');
    expect(r.maskedText, isNot(contains('N.')), reason: r.maskedText);
  });
}

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1579 : sur un planning, « A92734⇥Soir⇥Nuit » n'est pas un code postal et
/// sa commune. Noms et matricules inventés.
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

  test('sans colonne reconnue, les chiffres restent masqués', () async {
    for (final (texte, attendu) in [
      ('A92734\tSoir\tNuit', 'A[ADRESSE_1]\tSoir\tNuit'),
      ('A92734\t\tRepos\t\t7h-14h', 'A[ADRESSE_1]\t\tRepos\t\t7h-14h'),
      ('92734\tSoir\tM2\n', '[ADRESSE_1]\tSoir\tM2\n'),
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, attendu);
    }
  });

  // Les cas de la sonde de #2182 : un seul code, puis une initiale, un nom ou
  // une fin de ligne. Rien ne doit changer.
  for (final (texte, secrets) in [
    ('A92734\tSoir', ['92734']),
    ('CP25000\tNuit', ['25000']),
    ('A92734\tJ. Brenholec', ['92734', 'J.']),
    ('A92734\tS. Le Goff', ['92734', 'S.']),
    ('A92734\tRepos\nJulie', ['92734', 'Repos', 'Julie']),
    ('A92734\tJour, Julie', ['92734', 'Jour', 'Julie']),
    ('A92734\tRepos\tJulie', ['92734', 'Repos']),
    // Une lettre seule peut être une initiale : elle ne compte pas pour un code.
    ('A92734\tRepos\tJ', ['92734', 'Repos']),
    ('A92734\tJ\tRepos', ['92734', 'J\t']),
    ('39100\tDole', ['39100', 'Dole']),
    ('Zorvanec Julie\t39100\tDole', ['39100', 'Dole']),
    ('Code postal\tVille\n39100\tDole\n', ['39100', 'Dole']),
  ]) {
    test('reste masqué : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      for (final s in secrets) {
        expect(r.maskedText, isNot(contains(s)), reason: r.maskedText);
      }
    });
  }
}

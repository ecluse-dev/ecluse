/// P2-1017 (décision 271) : date de naissance derrière un libellé anglais ou
/// technique, ou avec des mots entre le libellé et la date. Dates synthétiques.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  const d = DateNaissanceDetector();

  List<String> dates(String texte) => [
        for (final e in d.detect(texte)) texte.substring(e.start, e.end),
      ];

  group('masquées', () {
    for (final texte in [
      '<birth>1984-07-02</birth>',
      '"birth": "1984-07-02"',
      'birth: 1984-07-02',
      'birth=1984-07-02',
      '"birthday": "1984-07-02"',
      '"employee_birth": "1984-07-02"',
      '"patient_date_of_birth": "1984-07-02"',
      '<user_dob>1984-07-02</user_dob>',
      'date de naissance de l’employé : 1984-07-02',
      "Date de naissance de l'employée : 1984-07-02",
      'Date de naissance du propriétaire : 1984-07-02',
      'Date de naissance de la personne concernée : 1984-07-02',
      'DDN du patient : 1984-07-02',
      'Date de naissance de M. Zorglub : 1984-07-02',
      'Date de naissance du Dr. Quenelle Zorglub : 1984-07-02',
      'Date of birth of the employee: 1984-07-02',
    ]) {
      test(texte, () => expect(dates(texte), ['1984-07-02']));
    }
  });

  group('témoins lisibles', () {
    for (final texte in [
      '<invoiceDate>2026-01-05</invoiceDate>',
      '<birth></birth> 2026-01-05',
      '<birth/><invoiceDate>2026-01-05</invoiceDate>',
      '"rebirth": "2026-01-05"',
      'The birth 2026-01-05 was announced.',
      'Date de naissance du registre mise à jour le 2026-01-05.',
      'Date de naissance du résident inconnue, entrée : 2026-01-05',
      'Date de naissance du résident à vérifier avant la visite : 2026-01-05',
      'Date de facture du propriétaire : 2026-01-05',
    ]) {
      test(texte, () => expect(dates(texte), isEmpty));
    }
  });

  test('la date de facture du même XML reste lisible', () async {
    const texte = '<client><birth>1984-07-02</birth>'
        '<invoiceDate>2026-01-05</invoiceDate></client>';
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, isNot(contains('1984-07-02')));
    expect(r.maskedText, contains('2026-01-05'));
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });
}

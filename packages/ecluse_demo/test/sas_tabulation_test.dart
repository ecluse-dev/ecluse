// P2-1870 : une rangée « Prénom→Nom » donne un jeton par cellule, et le sas
// retient la mention entière. Données inventées.
import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:test/test.dart';

void main() {
  for (final (rangee, suite) in [
    ('Kelthoum\tZorbavel', 'Zorbavel a mal dormi.'),
    ('Kelthoum\tZorbavel', 'kelthoum a mal dormi.'),
    ('Julie\tde la Zorbavel', 'Zorbavel a mal dormi.'),
    ('Julie\tLe d’Arzembouy', 'Visite de d’Arzembouy hier.'),
    ('Mme Julie\tde la\tZorbavel', 'zorbavel a mal dormi.'),
    ('LEGARREC\tKelthoum', 'LEGARREC a mal dormi.'),
    ('QUORVAUX\tKelthoum', 'la fille de quorvaux rappelle'),
    ('Kelthoum\tZorbavel\t06 39 98 12 34', 'Visite de Zorbavel hier.'),
  ]) {
    test('suite masquée : ${rangee.replaceAll('\t', '→')} puis « $suite »',
        () async {
      final sas = SasSession();
      addTearDown(sas.clear);
      final premier = await sas.redact(rangee);
      expect(
          '\t'.allMatches(premier.text).length, '\t'.allMatches(rangee).length);
      final second = await sas.redact(suite);
      for (final nom in [
        'Kelthoum',
        'kelthoum',
        'Zorbavel',
        'zorbavel',
        'Arzembouy',
        'LEGARREC',
        'quorvaux',
      ]) {
        expect(second.text, isNot(contains(nom)));
      }
      expect(sas.restore(second.text).$1, suite);
    });
  }
}

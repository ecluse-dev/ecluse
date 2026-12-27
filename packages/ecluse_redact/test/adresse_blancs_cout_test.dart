// P2-1405 : « 12 rue » suivi de 2 000 espaces bloquait la lecture 53 s. Les
// blancs qui précèdent le nom de voie étaient partagés de toutes les façons
// entre le séparateur, le nom et ce qui le suit.
import 'package:ecluse_redact/src/heuristics/adresse_detector.dart';
import 'package:test/test.dart';

void main() {
  const detecteur = AdresseDetector();
  const formes = {
    'espaces': ' ',
    'tabulations': '\t',
    'insécables': '\u00A0',
    'fines insécables': '\u202F',
    'espace et tabulation': ' \t',
    'deux espaces et tabulation': '  \t',
    'espace et insécable': ' \u00A0',
    'retours à la ligne': '\n',
    'retours Windows': '\r\n',
    'espace et retour': ' \n',
  };
  const debuts = ['12 rue', 'rue', '12, avenue', '12 grande rue'];

  for (final forme in formes.entries) {
    test('coût borné : ${forme.key}', () {
      // Borne large pour une machine chargée : avant correction, la seule
      // forme « espaces » dépassait trois minutes au total.
      final montre = Stopwatch()..start();
      for (final debut in debuts) {
        final blancs = forme.value * (4000 ~/ forme.value.length);
        detecteur.detect('$debut${blancs}fin');
      }
      expect(montre.elapsedMilliseconds, lessThan(4000));
    }, timeout: const Timeout(Duration(minutes: 5)));
  }

  // La correction ne change aucune lecture : ces formes, à blancs multiples
  // ou mêlés, donnaient déjà ces valeurs.
  const lectures = {
    '12 rue  70000 Vesoul': '12 rue  70000 Vesoul',
    'rue   des Lilas, 75015 Paris': 'rue   des Lilas, 75015 Paris',
    '12 rue \t \t des Lilas   75015 Paris':
        '12 rue \t \t des Lilas   75015 Paris',
    '12 rue  \n70000 Vesoul': '12 rue  \n70000 Vesoul',
    '12 grande rue  des Lilas 75015 Paris':
        '12 grande rue  des Lilas 75015 Paris',
  };
  for (final cas in lectures.entries) {
    test('lecture inchangée : ${cas.key.replaceAll('\n', r'\n')}', () {
      expect(
        detecteur.detect(cas.key).map((e) => e.value),
        contains(cas.value),
      );
    });
  }

  test('une longue suite de blancs devant le nom de voie reste lue', () {
    final texte = '12 rue${' ' * 500}des Lilas, 75015 Paris';
    expect(detecteur.detect(texte).single.value, texte);
  });
}

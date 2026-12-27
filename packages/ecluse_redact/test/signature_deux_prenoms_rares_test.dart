import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1481 : « Prénom Nom et Prénom Nom » à prénoms rares. Personnes inventées.
void main() {
  const paires = [
    ['Famata Drizorba', 'Louwan Quibaba'],
    ['Rakhim Zorguequi', 'Julie Martin'],
    ['Julie Martin', 'Adanna Dribalom'],
  ];
  final places = <String, String Function(String)>{
    'formule et téléphone': (l) => 'Cordialement,\n\n$l\n06 39 98 34 21',
    'tiret': (l) => 'Voici le document.\n\n— $l',
    'fin de texte': (l) => 'Voici le document.\n\n$l',
    'tête': (l) => '$l\n06 39 98 34 21',
  };

  test('les deux noms sont masqués, « et » reste lisible', () async {
    for (final p in places.entries) {
      for (final [a, b] in paires) {
        final texte = p.value('$a et $b');
        final r = await Ecluse.redact(texte);
        for (final mot in '$a $b'.split(' ')) {
          expect(r.maskedText, isNot(contains(mot)), reason: '${p.key} $a $b');
        }
        expect(r.maskedText, contains('] et ['), reason: '${p.key} $a $b');
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
    }
  });

  test('sans les deux prénoms au fichier, la ligne reste lisible', () async {
    for (final ligne in [
      'Verte Rive et Grande Halle',
      'Atelier Zorguequi et Fils Dribalom',
      'Famata Drizorba et Atelier Quibaba',
    ]) {
      final r = await Ecluse.redact('Voici le document.\n\n$ligne');
      expect(r.maskedText, contains(ligne));
    }
  });
}

// P2-1266 (forme « signature ») : le nom derrière une formule de clôture d'un
// écrit d'avocat, sur la même ligne ou la suivante. Noms inventés.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// 200 patronymes inventés, construits par syllabes.
final List<String> _noms = [
  for (final a in [
    'Vaur',
    'Kerv',
    'Quorv',
    'Brisv',
    'Stelm',
    'Drouv',
    'Talt',
    'Zerv'
  ])
    for (final b in ['a', 'e', 'i', 'o', 'u'])
      for (final c in ['lec', 'vault', 'nec', 'dron', 'quet']) '$a$b$c',
];

const _formes = [
  'Confraternellement, ',
  'Confraternellement,\n',
  'Bien confraternellement,\n\n',
  'Votre bien dévoué, ',
  'Votre dévouée,\n',
  'Cordialement, ',
  'Bien à vous, ',
  'Respectueusement, ',
];

Future<String> _masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  test('200 signatures : 5 % en clair au plus', () async {
    final restes = <int>[];
    for (var i = 0; i < _noms.length; i++) {
      final sortie = await _masque('${_formes[i % _formes.length]}${_noms[i]}');
      if (sortie.contains(_noms[i])) restes.add(i);
    }
    expect(restes.length, lessThanOrEqualTo(10), reason: '$restes');
  });

  test('structures, communes et mots de politesse restent lisibles', () async {
    for (final t in [
      'Cordialement, Le secrétariat',
      'Confraternellement, Le Bâtonnier',
      'Confraternellement,\nVotre Conseil',
      'Cordialement, RH',
      'Confraternellement, Le Cabinet',
      'Cordialement, Service Paie',
      'Cordialement, La Direction',
      'Cordialement, Merci',
      'Cordialement, à bientôt',
      'Bien à vous, Maître',
      'Cordialement, Nous restons disponibles.',
      'Besançon c/ Dijon',
    ]) {
      expect(await _masque(t), t);
    }
  });
}

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-977 : « Rappel le 03/05 06 39 98 41 27 » : la fenêtre commence dans la
/// date (ou l'heure) et s'arrête avant la fin du numéro, dont les derniers
/// chiffres restaient lisibles. Numéros inventés : données synthétiques.

/// Paires du numéro d'indice [i] (200 numéros distincts).
List<String> _numero(int i) => [
      '06',
      '${10 + i % 89}',
      '${11 + (i * 7) % 80}',
      '${12 + (i * 3) % 80}',
      '${13 + (i * 11) % 80}',
    ];

String _deux(int n) => '$n'.padLeft(2, '0');

/// Écritures du numéro derrière la date ou l'heure.
const _ecritures = [' ', '.', '-', '\u00A0', ''];

/// Formes du préfixe, d'indice [i].
final _formes = <String, String Function(int)>{
  '/': (i) => '${_deux(1 + i % 9)}/${_deux(1 + i % 12)} ',
  '.': (i) => '${_deux(1 + i % 9)}.${_deux(1 + i % 12)} ',
  'espace (date)': (i) => '${_deux(1 + i % 9)} ${_deux(1 + i % 12)} ',
  'espace (heure)': (i) => 'à ${_deux(7 + i % 3)} ${_deux(i * 7 % 60)} ',
  'h': (i) => 'à ${_deux(7 + i % 3)} h ${_deux(i % 10)} ',
  'h collé': (i) => 'à ${_deux(7 + i % 3)}h${_deux(i % 10)} ',
  'jour à deux chiffres': (i) => '${13 + i % 15}/${_deux(1 + i % 9)} ',
  'année à deux chiffres': (i) => '${_deux(1 + i % 9)}/05/26 ',
};

/// Chiffres encore lisibles hors des jetons, derrière le préfixe.
String _reste(String masque) => masque
    .substring(masque.indexOf('Rappel') + 6)
    .replaceAll(RegExp(r'\[[A-Z_]+[0-9]+\]'), '');

void main() {
  for (final MapEntry(key: nom, value: forme) in _formes.entries) {
    test('forme « $nom » : aucun chiffre du numéro lisible', () async {
      final fuites = <String>[];
      for (var i = 0; i < 200; i++) {
        final numero = _numero(i).join(_ecritures[i % _ecritures.length]);
        final texte = 'Rappel le ${forme(i)}$numero merci';
        final masque = (await Ecluse.redact(texte)).maskedText;
        // Le numéro suit le préfixe : rien de lui ne doit rester.
        final reste = _reste(masque);
        final queue = reste.substring(0, reste.indexOf('merci'));
        final chiffresPrefixe =
            forme(i).replaceAll(RegExp('[^0-9]'), '').length;
        final lisibles = queue.replaceAll(RegExp('[^0-9]'), '');
        if (lisibles.length > chiffresPrefixe ||
            masque.contains(RegExp(r'\][ .\-]?[0-9]'))) {
          fuites.add(texte);
        }
      }
      expect(fuites, isEmpty, reason: '${fuites.length} / 200');
    });
  }

  test('une date suivie de nombres sans téléphone n’est pas masquée', () async {
    for (final texte in [
      'Le 03/05 150 repas servis.',
      'Vu le 03/05 à 09 30, 12 résidents présents.',
      'Compte rendu du 03/05/2026 : 04 lits libres.',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });

  test('la date qui suit un numéro n’est pas entamée', () async {
    for (final date in ['11/10/1973', '04.07.1972', '26-11-1965']) {
      final masque = (await Ecluse.redact('Contact 03 53 01 06 05 $date merci'))
          .maskedText;
      expect(masque, contains(date), reason: masque);
    }
  });

  test('témoins : 40 dates ou heures suivies de nombres, au plus 10 %',
      () async {
    const prefixes = [
      'Le 03/05',
      'Le 03.05',
      'Vu à 09 30',
      'À 9h05',
      'Le 07/09/26',
    ];
    const suites = [
      '150 repas servis.',
      'lits 04 05 06 libres.',
      'effectif 06 puis 08 puis 09.',
      '12 résidents, 03 absents.',
      'codes 0450 0460 0470.',
      'soit 09 sur 24 places.',
      '08 entrées 07 sorties 05 transferts.',
      'tension 12 8, pouls 07 09 11.',
    ];
    var masques = 0;
    for (final p in prefixes) {
      for (final s in suites) {
        if ((await Ecluse.redact('$p $s')).maskedText != '$p $s') masques++;
      }
    }
    expect(masques, lessThanOrEqualTo(4), reason: '$masques / 40');
  });
}

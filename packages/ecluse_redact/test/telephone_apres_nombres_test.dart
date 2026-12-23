import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-991 : derrière un à trois nombres (« Chambre 03 72 06 39 98 41 27 »),
/// la fenêtre du numéro commence trop tôt et ses derniers chiffres restaient
/// lisibles. Numéros dans la tranche réservée à la fiction (06 39 98), autres
/// nombres tirés au sort. Données synthétiques.

String _deux(int n) => n.toString().padLeft(2, '0');

/// Numéro fictif et sa fin (les deux dernières paires).
(String, String) _numero(Random alea, String sep) {
  final paires = ['06', '39', '98', '41', _deux(10 + alea.nextInt(90))];
  return (paires.join(sep), paires.sublist(3).join(sep));
}

/// Nombre de deux chiffres : une fois sur deux de la forme « 0X », celle qui
/// ouvre une fenêtre.
String _nombre(Random alea, {required bool zero}) => zero || alea.nextBool()
    ? '0${1 + alea.nextInt(9)}'
    : _deux(10 + alea.nextInt(90));

Future<String> _masque(String t) async {
  final r = await Ecluse.redact(t);
  expect(Ecluse.restore(r.maskedText, r.mapping), t);
  return r.maskedText;
}

void main() {
  for (final etiquette in ['Chambre', 'Lit', 'Poste', 'Box']) {
    for (final (devant, zero) in [
      for (var n = 1; n <= 3; n++) ...[(n, false), (n, true)],
    ]) {
      final forme = zero ? ' en « 0X »' : '';
      test('200 « $etiquette » + $devant nombre(s)$forme : rien en clair',
          () async {
        final alea = Random(991 + devant);
        final fuites = <String>[];
        for (var i = 0; i < 200; i++) {
          final (numero, fin) = _numero(alea, ' ');
          final nombres = [
            for (var j = 0; j < devant; j++) _nombre(alea, zero: zero)
          ];
          final suite = ['.', ' merci.', '\n', ' (fille).', ' le soir.'];
          final t = '$etiquette ${nombres.join(' ')} $numero${suite[i % 5]}';
          final m = await _masque(t);
          // Aucune paire du numéro ne doit rester : ni la fin, ni la fin seule.
          final jetons = m.replaceAll(RegExp(r'\[\w+_\d+\]'), '§');
          if (m.contains(fin) || RegExp(r'§[ ]?[0-9]{2}').hasMatch(jetons)) {
            fuites.add('$t => $m');
          }
        }
        expect(fuites, isEmpty,
            reason: '${fuites.length} / 200, ex. ${fuites.take(3).toList()}');
      });
    }
  }

  // Les trois bornes : la sortie de ces suites sans téléphone voulu reste
  // celle d'avant la règle (la première lecture, plus ancienne, est gardée).
  for (final (nom, texte, resteLisible) in [
    ('liste de dates', 'Présences 17/12 05/03 08/11 02/04 09/10.', '/10.'),
    ('quatre nombres devant', 'TA 08 77 09 81 06 72 75 68', ' 72 75 68'),
    ('paire derrière', 'Lots 45 03 72 06 39 98 41 27 55 reçus.', ' 55 reçus.'),
  ]) {
    test('borne « $nom » : la suite n’est pas lue plus loin', () async {
      expect(await _masque(texte), endsWith(resteLisible));
    });
  }
}

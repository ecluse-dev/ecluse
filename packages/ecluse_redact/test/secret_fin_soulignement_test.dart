import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1089 : la vue de détection retirait comme marque Markdown un « _ » qui
// appartient à une clé (« …x_ », « …x_- », « …-_x »), et la clé partait en
// clair. Clés fabriquées à la volée, aucune n'est réelle.

const _alnum = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';

// Préfixe et longueur après préfixe.
const _formes = [('AIza', 35), ('EAAA', 60), ('sq0atp-', 22), ('GOCSPX-', 28)];

// « -_x » : la marque au milieu de la clé était retirée elle aussi.
const _fins = ['_', '-', '_-', '-_q'];

String _cle(Random alea, String prefixe, int longueur, String fin) =>
    prefixe +
    List.generate(
            longueur - fin.length, (_) => _alnum[alea.nextInt(_alnum.length)])
        .join() +
    fin;

const _phrases = [
  ('La clé est ', ''),
  ('La clé est ', '.'),
  ('clé : ', '\nSuite du message.'),
  ('', ''),
  ('Voici ', ' pour le test.'),
  ('**Clé :** ', ''),
  ('API key: ', ', merci.'),
];

void main() {
  test('500 clés par préfixe et par fin : masquées en entier', () async {
    final alea = Random(1089);
    var fuites = 0;
    for (final (prefixe, longueur) in _formes) {
      for (final fin in _fins) {
        for (var i = 0; i < 500; i++) {
          final cle = _cle(alea, prefixe, longueur, fin);
          final (avant, apres) = _phrases[i % _phrases.length];
          final r = await Ecluse.redact('$avant$cle$apres');
          // Ce qui entoure la clé reste tel quel, ponctuation comprise.
          if (r.maskedText != '$avant[SECRET_1]$apres') fuites++;
        }
      }
    }
    expect(fuites, 0);
  });

  test('dossier : masquées, et jamais restaurées', () async {
    final alea = Random(2089);
    var defauts = 0;
    for (final (prefixe, longueur) in _formes) {
      for (final fin in _fins) {
        final dossier = Dossier();
        for (var i = 0; i < 25; i++) {
          final cle = _cle(alea, prefixe, longueur, fin);
          final r = await Ecluse.redact('La clé est $cle.', dossier: dossier);
          if (r.maskedText != 'La clé est [SECRET_${i + 1}].') defauts++;
          if (dossier.restore(r.maskedText).contains(cle)) defauts++;
        }
      }
    }
    expect(defauts, 0);
  });

  test('mot de passe écrit derrière son libellé : soulignement gardé',
      () async {
    for (final valeur in ['Abc12x_', 'Abc12x_-', '_Abc12x', 'Ab_-12cd']) {
      final r = await Ecluse.redact('mdp : $valeur');
      expect(r.maskedText, 'mdp : [SECRET_1]');
    }
  });

  test('l’italique autour d’une valeur reste une mise en forme', () async {
    final r = await Ecluse.redact('mdp : _Abc12x_');
    expect(r.maskedText, 'mdp : _[SECRET_1]_');
  });
}

import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Propriété de P2-913 (décisions 251 et 252) : une lettre ou un chiffre
/// couvert par une détection d'un détecteur par défaut ne reste jamais en clair
/// parce qu'une autre détection, qui la chevauche, a été préférée. Toutes les
/// valeurs sont fabriquées, les clés calculées.

const _prenoms = ['Marie', 'Paul', 'Solène', 'Ange', 'Claire', 'Noor', 'Jean'];
const _noms = [
  'Vasperlac',
  'Brilmon',
  'Kervadec',
  'Zorblan',
  'Martin',
  'Petit'
];
const _voies = ['rue des lilas', 'rue Pasteur', 'avenue de la Gare'];
const _villes = ['besançon', 'Vesoul', 'Lure', 'Saint-Loup'];
const _liants = ['', ' ', ' ', ' ', '.', '-', '_', '\n', ', ', ' : ', ' de '];

String _chiffres(Random g, int n) =>
    [for (var i = 0; i < n; i++) g.nextInt(10)].join();

String _nir(Random g) {
  final base = '${1 + g.nextInt(2)}${_chiffres(g, 2)}'
      '${(1 + g.nextInt(12)).toString().padLeft(2, '0')}'
      '${10 + g.nextInt(80)}${_chiffres(g, 6)}';
  final cle = 97 - int.parse(base) % 97;
  return '$base${cle.toString().padLeft(2, '0')}';
}

String _iban(Random g) {
  final bban = _chiffres(g, 23);
  // « FR00 » vaut 152700 ; la clé rend le reste modulo 97 égal à 1.
  final cle = 98 - (BigInt.parse('${bban}152700') % BigInt.from(97)).toInt();
  return 'FR${cle.toString().padLeft(2, '0')}$bban';
}

String _piece(Random g) {
  String un(List<String> l) => l[g.nextInt(l.length)];
  return switch (g.nextInt(12)) {
    0 => 'Mme ${un(_prenoms)} ${un(_noms)}',
    1 => '${un(_prenoms)} ${un(_noms).toUpperCase()}',
    2 => un(_noms),
    3 => '${1 + g.nextInt(90)} ${un(_voies)}',
    4 => '${_chiffres(g, 5)} ${un(_villes)}',
    5 => '${un(const ['a', 'jean'])}.${un(const ['b', 'kervadec'])}'
        '@exemple.fr',
    6 => '06 39 98 ${_chiffres(g, 2)} ${_chiffres(g, 2)}',
    7 => 'né le 1${g.nextInt(10)}/0${1 + g.nextInt(9)}/19${_chiffres(g, 2)}',
    8 => _nir(g),
    9 => _iban(g),
    10 => un(const ['EHPAD', 'foyer', 'Centre hospitalier de', 'habite']),
    _ => un(const ['Vu', 'Tél', 'NIR', 'RPPS', 'ADELI', 'jours', '150 euros']),
  };
}

String _phrase(Random g) {
  final b = StringBuffer(_piece(g));
  for (var i = 0, n = 1 + g.nextInt(4); i < n; i++) {
    b
      ..write(_liants[g.nextInt(_liants.length)])
      ..write(_piece(g));
  }
  return b.toString();
}

final RegExp _alnum = RegExp(r'[\p{L}\p{N}]', unicode: true);

final RegExp _civiliteDevantCourriel = RegExp(r'Mme(?= [^@\n]*@exemple\.fr)');

void main() {
  test(
      'aucun caractère détecté ne reste en clair, restauration exacte '
      '(20 000 phrases, graine 913)', () async {
    final g = Random(913);
    var enClair = 0;
    var inexactes = 0;
    final exemples = <String>[];
    for (var n = 0; n < 20000; n++) {
      final texte = _phrase(g);
      final r = await Ecluse.redact(texte);
      if (Ecluse.restore(r.maskedText, r.mapping) != texte) inexactes++;
      final couvert = List.filled(texte.length, false);
      for (final e in r.entities) {
        couvert.fillRange(e.start, e.end, true);
      }
      // P2-374, choix écrit : une civilité laissée devant un courriel n'est
      // pas un nom.
      for (final m in _civiliteDevantCourriel.allMatches(texte)) {
        couvert.fillRange(m.start, m.end, true);
      }
      // Le moteur lit une vue où les fins de ligne sont unifiées : seul ce qu'un
      // détecteur voit sur le texte ET sur le texte d'une seule ligne est à
      // coup sûr une détection d'avant résolution.
      var fuite = false;
      final uneLigne = texte.replaceAll('\n', ' ');
      for (final d in Ecluse.defaultDetectors) {
        final vus = List.filled(texte.length, false);
        for (final e in await d.detect(NormalizedText.identity(uneLigne))) {
          vus.fillRange(e.start, e.end, true);
        }
        for (final e in await d.detect(NormalizedText.identity(texte))) {
          for (var k = e.start; k < e.end; k++) {
            if (vus[k] && !couvert[k] && _alnum.hasMatch(texte[k])) {
              fuite = true;
            }
          }
        }
      }
      if (fuite) {
        enClair++;
        if (exemples.length < 30) {
          exemples.add('$n « ${texte.replaceAll('\n', '⏎')} » → '
              '« ${r.maskedText.replaceAll('\n', '⏎')} »');
        }
      }
    }
    expect(inexactes, 0);
    expect(enClair, 0, reason: exemples.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 8)));

  test('dans un dossier de plusieurs pièces, restauration exacte (graine 9131)',
      () async {
    final g = Random(9131);
    for (var d = 0; d < 300; d++) {
      final dossier = Dossier();
      for (var p = 0; p < 6; p++) {
        final texte = _phrase(g);
        final r = await Ecluse.redact(texte, dossier: dossier);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte,
            reason: 'dossier $d, pièce $p');
        expect(dossier.restore(r.maskedText), texte,
            reason: 'dossier $d, pièce $p');
      }
    }
  }, timeout: const Timeout(Duration(minutes: 4)));

  // Valeurs fabriquées ; chaque ligne laissait des caractères partir en clair.
  for (final (texte, secrets) in [
    (
      'habite 12 rue des lilas 25000 besançon a.b@exemple.fr',
      ['lilas', 'besançon', '.b@exemple.fr'],
    ),
    (
      'Zorblan RPPS 06 39 98 32 54 4 avenue de la Gare',
      ['avenue', 'Gare'],
    ),
  ]) {
    test('rien ne reste en clair : $texte', () async {
      final r = await Ecluse.redact(texte);
      for (final secret in secrets) {
        expect(r.maskedText, isNot(contains(secret)));
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // Cas du rapport de sonde de #1398 : masqués sur `main`, ils doivent le
  // rester (la règle de casse qui les démasquait n'est pas fusionnée).
  for (final (texte, secret) in [
    ('Signé : J.Martin1', 'Martin'),
    ('Signé: J.Martin1\nFin de note.', 'Martin'),
    ('Vu par : J.Martin2', 'Martin'),
    ('Référent : M.Petit/2', 'Petit'),
    ('Auteur : J.Vasperlac1', 'Vasperlac'),
    ('Signé : J.Martin1\nTél 06 39 98 41 27', 'Martin'),
    ('Rédigé par : S.Perrot12', 'Perrot'),
    ('  Validé par : P.Boulanger1 ', 'Boulanger'),
    ('Signé : J.Martin1, IDE', 'Martin'),
    ('Signé : J.Martin1\nMerci de contacter brilmon demain.', 'Martin'),
  ]) {
    test('sonde #1398 : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(secret)));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  test('un morceau de nom n\'établit pas de patronyme', () {
    DetectedEntity e(EntityType t, int a, int b) => DetectedEntity(
        type: t, start: a, end: b, value: 'x' * (b - a), confidence: 0.9);
    final r = resolveOverlaps([
      e(EntityType.etablissement, 0, 20),
      e(EntityType.nom, 15, 30),
    ]);
    expect(r.last.type, EntityType.nom);
    expect(r.last.confidence, 0.4);
  });
}

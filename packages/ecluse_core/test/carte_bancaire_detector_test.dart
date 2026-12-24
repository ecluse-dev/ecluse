import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

// Cartes bancaires (P2-1007, décision 270). Tous les numéros sont calculés à
// partir d'une graine fixe (préfixe, tirage, clé de Luhn) : aucun n'est copié
// d'une carte réelle.

/// (préfixe, longueur) de réseaux connus.
const _reseaux = [
  ('4', 13), ('4', 16), ('4', 19), ('51', 16), ('55', 16), ('2221', 16), //
  ('2720', 16), ('34', 15), ('37', 15), ('36', 14), ('300', 14), ('65', 16),
  ('3528', 16), ('62', 19), ('50', 16), ('6759', 18),
];

String _chiffres(Random r, int n) =>
    List.generate(n, (_) => r.nextInt(10)).join();

String _numero(Random r, String prefixe, int longueur, {bool juste = true}) {
  final corps = '$prefixe${_chiffres(r, longueur - prefixe.length - 1)}';
  final cle =
      List.generate(10, (i) => i).firstWhere((i) => isLuhnValid('$corps$i'));
  return '$corps${juste ? cle : (cle + 1) % 10}';
}

String _groupe(String n, String sep) {
  if (n.length == 15) {
    return [n.substring(0, 4), n.substring(4, 10), n.substring(10)].join(sep);
  }
  if (n.length == 14) {
    return [n.substring(0, 4), n.substring(4, 10), n.substring(10)].join(sep);
  }
  return [
    for (var i = 0; i < n.length; i += 4)
      n.substring(i, i + 4 > n.length ? n.length : i + 4)
  ].join(sep);
}

const _ecritures = <String, String>{
  'collé': '',
  'espaces': ' ',
  'tirets': '-',
  'insécables': '\u00A0',
  'doubles espaces': '  ',
};

void main() {
  const detector = CarteBancaireDetector();
  bool couvre(List<DetectedEntity> e, String texte, String v) {
    final a = texte.indexOf(v);
    return e.any((x) => x.start <= a && x.end >= a + v.length);
  }

  for (final ecriture in _ecritures.entries) {
    test('0 / 200 en clair, écriture ${ecriture.key}', () {
      var enClair = 0;
      for (final (prefixe, longueur) in _reseaux) {
        final r = Random(42);
        for (var i = 0; i < 200; i++) {
          final n = _numero(r, prefixe, longueur);
          final v = ecriture.value.isEmpty ? n : _groupe(n, ecriture.value);
          for (final texte in [
            'Paiement par $v, merci.',
            'CB : $v.',
            'Numéro $v (expire 08/29)',
          ]) {
            if (!couvre(detector.detect(texte), texte, v)) enClair++;
          }
        }
      }
      expect(enClair, 0);
    });
  }

  test('clé fausse : masquée derrière un libellé, lisible sinon', () {
    final r = Random(3);
    for (var i = 0; i < 200; i++) {
      final v = _groupe(_numero(r, '4', 16, juste: false), ' ');
      for (final libelle in [
        'carte',
        'CB',
        'Carte bancaire :',
        'carte n°',
        'Carte de crédit =',
      ]) {
        final texte = '$libelle $v.';
        final e = detector.detect(texte);
        expect(couvre(e, texte, v), isTrue, reason: libelle);
        expect(e.single.confidence, CarteBancaireDetector.confianceCleFausse);
      }
      expect(detector.detect('Commande $v.'), isEmpty);
    }
  });

  test('expiration et cryptogramme à côté d’une carte seulement', () {
    const n = '4000 0000 0000 0002';
    for (final (texte, attendus) in [
      ('CB $n, expire 08/29, CVC 123.', ['08/29', '123']),
      ('CB $n 08/29', ['08/29']),
      (
        'CB $n\nDate d’expiration : 08/2029\nCryptogramme : 4567',
        ['08/2029', '4567']
      ),
      ('CB $n valable jusqu’au 11-28', ['11-28']),
    ]) {
      final valeurs = detector.detect(texte).map((e) => e.value).toList();
      expect(valeurs, containsAll([n, ...attendus]), reason: texte);
      expect(valeurs, hasLength(attendus.length + 1), reason: texte);
    }
    for (final texte in [
      'Yaourt : expire 08/29, CVC 123.',
      'Rendez-vous 08/29 à la pharmacie.',
    ]) {
      expect(detector.detect(texte), isEmpty, reason: texte);
    }
  });

  test('ni SIRET, ni NIR, ni IBAN', () {
    final r = Random(5);
    for (var i = 0; i < 200; i++) {
      // SIRET commençant par 3 : SIREN à clé juste, puis NIC, clé juste.
      final siren = _numero(r, '36', 9);
      final siret = _numero(r, '${siren}00', 14);
      expect(detector.detect('SIRET $siret'), isEmpty);
      expect(
          detector.detect('${siret.substring(0, 3)} ${siret.substring(3, 6)} '
              '${siret.substring(6, 9)} ${siret.substring(9)}'),
          isEmpty);
      final groupes = _groupe(_numero(r, '4', 16), ' ');
      expect(detector.detect('FR76 $groupes 1234 567'), isEmpty);
    }
  });

  test('un NIR à clé juste n’est pas une carte', () {
    final r = Random(11);
    for (var i = 0; i < 200; i++) {
      final corps = '${1 + r.nextInt(2)}${_chiffres(r, 4)}'
          '${(10 + r.nextInt(85))}${_chiffres(r, 6)}';
      final cle = 97 - int.parse(corps) % 97;
      final nir = '$corps${cle.toString().padLeft(2, '0')}';
      expect(detector.detect('NIR $nir'), isEmpty);
    }
  });

  test('un IBAN qui contient un numéro à clé de carte reste un IBAN seul', () {
    // IBAN synthétique à clé juste dont les groupes du milieu passent Luhn.
    final r = Random(13);
    final carte = _numero(r, '4', 16);
    final bban = '1234$carte'.padRight(23, '0');
    final reste = BigInt.parse('${bban}152700') % BigInt.from(97);
    final cle = (98 - reste.toInt()).toString().padLeft(2, '0');
    final texte = 'IBAN FR$cle $bban';
    final entites =
        resolveOverlaps(const IbanDetector(cartes: true).detect(texte));
    expect(entites.single.type, EntityType.iban);
  });

  test('longs numéros sans libellé : masqués à tort 5 % au plus', () {
    final r = Random(42);
    var aTort = 0;
    const n = 2000;
    for (var i = 0; i < n; i++) {
      final numero = _chiffres(r, 13 + r.nextInt(7));
      final texte = switch (i % 3) {
        0 => 'Commande $numero expédiée.',
        1 => 'Colis suivi $numero.',
        _ => 'Compteur : $numero kWh.',
      };
      if (detector.detect(texte).isNotEmpty) aTort++;
    }
    // ignore: avoid_print
    print('témoins longs numéros masqués : $aTort / $n');
    expect(aTort, lessThanOrEqualTo(n ~/ 20));
  });

  test('aucune valeur dans un toString', () {
    final e = detector.detect('CB 4000 0000 0000 0002');
    expect(e.toString(), isNot(contains('4000')));
  });
}

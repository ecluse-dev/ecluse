import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1136 : carte d'identité et plaque à quelques mots du libellé, en
// minuscules ou en groupes. Valeurs fabriquées.

const _lettres = 'ABCDEFGHJKLMNPRSTVWXYZ';

String _l(Random a, int n) =>
    List.generate(n, (_) => _lettres[a.nextInt(22)]).join();

String _cni(Random a) {
  final s = List.generate(9, (_) => _lettres[a.nextInt(22)]);
  for (var k = 0; k < 1 + a.nextInt(2); k++) {
    s[a.nextInt(9)] = '${a.nextInt(10)}';
  }
  return s.join();
}

String _ancienne(Random a) =>
    '${1 + a.nextInt(9999)} ${_l(a, 1 + a.nextInt(3))} '
    '${[25, 70, 90, 39][a.nextInt(4)]}';

String _siv(Random a, String sep) =>
    [_l(a, 2), '${100 + a.nextInt(900)}', _l(a, 2)].join(sep);

Future<int> _enClair(
  String Function(Random) valeur,
  String Function(String) phrase,
) async {
  final alea = Random(1136);
  var clair = 0;
  for (var i = 0; i < 200; i++) {
    final v = valeur(alea);
    final r = await Ecluse.redact(phrase(v));
    final reste =
        r.maskedText.replaceAll(RegExp(r'\[[A-Z_]+\d+\]'), '').toLowerCase();
    if (v.toLowerCase().split(RegExp('[ -]')).any(
          (p) => p.length >= 3 && reste.contains(p),
        )) {
      clair++;
    }
  }
  return clair;
}

void main() {
  // Décision 306 : une plaque n'est pas toujours celle d'un véhicule.
  test('plaque de peau, de cuisson ou mesure en capitales : lisible', () async {
    for (final t in [
      'PLAQUE D’ECZÉMA : 12 MM 30',
      'La plaque de cuisson : 230 v 50 hz',
      'plaque dentaire : 12 ab 34',
      'PLAQUE DE 13 MM : 45 ML 30',
    ]) {
      expect((await Ecluse.redact(t)).maskedText, t);
    }
  });

  final cas = <String, (String Function(Random), String Function(String))>{
    'CNI de Mme': (_cni, (v) => 'CNI de Mme Quorvaux : $v.'),
    'carte d’identité du patient': (
      _cni,
      (v) => "La carte d'identité du patient : $v."
    ),
    'CNI (précision)': (_cni, (v) => 'CNI (copie au dossier) : $v.'),
    'numéro de sa CNI est': (_cni, (v) => 'Le numéro de sa CNI est le $v.'),
    'CNI en minuscules': (_cni, (v) => 'CNI : ${v.toLowerCase()}.'),
    'plaque en minuscules': (
      _ancienne,
      (v) => 'Immatriculation : ${v.toLowerCase()}.'
    ),
    '« Plaque » en minuscules': (
      _ancienne,
      (v) => 'Plaque : ${v.toLowerCase()}.'
    ),
    'plaque du véhicule': (
      _ancienne,
      (v) => 'Immatriculation du véhicule : $v.'
    ),
    'plaque (précision)': (
      _ancienne,
      (v) => 'Immatriculation (relevée ce matin) : $v.'
    ),
    'immatriculé à Vesoul': (
      _ancienne,
      (v) => 'Véhicule immatriculé à Vesoul $v.'
    ),
    'la plaque du fourgon est': (
      _ancienne,
      (v) => 'La plaque du fourgon est $v.'
    ),
    'plaque en milliers': (
      (a) => '${1 + a.nextInt(8)} ${100 + a.nextInt(900)} ${_l(a, 2)} 25',
      (v) => 'Immatriculation : $v.'
    ),
    'SIV en groupes': ((a) => _siv(a, ' '), (v) => 'Immatriculation : $v.'),
    'SIV à distance': (
      (a) => _siv(a, '-'),
      (v) => 'Immatriculation du véhicule : ${v.toLowerCase()}.'
    ),
  };
  for (final MapEntry(key: nom, value: (valeur, phrase)) in cas.entries) {
    test('200 valeurs, $nom : 5 % en clair au plus', () async {
      expect(await _enClair(valeur, phrase), lessThanOrEqualTo(10));
    });
  }

  test('témoins : rien de masqué', () async {
    for (final t in [
      'CNI demandée le 12 mars : RENOUVELLEMENT en cours.',
      'CNI de la résidente : PERIMEE, à refaire.',
      "Carte d'identité : demande2 en cours",
      'Plaque du radiateur : 120 x 60 cm.',
      'Plaque : 1200 mm 75',
      'La plaque est de 120 cm.',
      'Plaque du four : de 120 cm.',
      'Sa plaque en métal est à 300 m.',
      'Immatriculation de la société : 12 mai 25.',
      'La plaque de plâtre mesure 120 sur 80.',
      'Immatriculation en cours. Commande : 12 AB 25.',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, t);
    }
  });
}

// Phrases composées au hasard pour comparer deux révisions du moteur (P2-924).
//
// Usage (lancé par `bench/compare_aleatoire.sh`, qui fait la comparaison) :
//   dart run tool/compare_aleatoire.dart genere <nombre> <graine> <corpus>
//   dart run tool/compare_aleatoire.dart rejoue <corpus> <prédictions>
//
// Pourquoi : les corpus de la garde de couverture ont des formes écrites à
// l'avance. Trois verdicts bloquants (#1398, #1412, #1424) venaient de
// détections voisines ou chevauchantes que personne n'avait écrites. Ici les
// morceaux sont collés au hasard, avec des séparateurs de mise en page.
//
// Tout est synthétique : noms et communes tirés de listes écrites ici,
// identifiants à clé calculée, téléphones des plages réservées à la fiction.
// Rien n'est imprimé sur la console, ni texte ni valeur.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';

const _prenoms = [
  'Marie', 'Jean', 'Camille', 'Nadia', 'Paul', 'Lucie', 'Karim', 'Rose', //
  'Pierre', 'Ousmane', 'Jean-Baptiste', 'Solène', 'Claude', 'Océane',
];
const _noms = [
  'Martin', 'Petit', 'Durand', 'Brisemotte', 'Ferrandou', 'Vuillemot', //
  'Perrusset', 'Le Goff', 'De La Tour', 'Roussel-Tissot', 'Nguyen', 'Blanc',
  'Allard', "N'Diaye",
];
const _communes = [
  'Besançon', 'Dole', 'Saint-Claude', 'Lure', 'Ornans', 'Paris', //
  'Lons-le-Saunier', 'Vesoul',
];
const _voies = [
  'rue des Lilas', 'avenue du Lac', 'chemin de la Fontaine', 'Grande Rue', //
  "rue de l'Église", 'impasse des Cerisiers', 'place du Marché',
];
const _etablissements = [
  'EHPAD Les Tilleuls', 'foyer La Roselière', 'CHU de Besançon', //
  'Centre hospitalier de Dole', 'clinique des Sapins', 'IME du Val',
  'association Les Glycines', 'ESAT Saint Joseph',
];
const _ordinaires = [
  'le', 'la', 'de', 'et', 'avec', 'pour', 'chez', 'Mme', 'M.', 'Dr', //
  'née', 'né le', 'dossier de', 'à la demande de', 'Tél :', 'Nom :',
  'Contact', 'Bonjour', 'Matin', 'Traitement', 'a confirmé', 'a demandé',
  'absent', 'lundi', 'chambre 12', 'à 14h', '2 comprimés', 'voir', 'urgent',
  'Total', 'CEDEX', 'bis', "c'est", 'date de naissance :', 'né(e) le',
  'Centre hospitalier de',
];

const _separateurs = {
  'espace': ' ',
  'insécable': '\u00A0',
  'insécable fine': '\u202F',
  'fin de ligne': '\n',
  'tabulation': '\t',
  'tiret': '-',
  'virgule': ', ',
  'point': '. ',
};

String _chiffres(Random r, int n) =>
    List.generate(n, (_) => r.nextInt(10)).join();

T _un<T>(Random r, List<T> liste) => liste[r.nextInt(liste.length)];

String _groupes(String s, int taille) => [
      for (var i = 0; i < s.length; i += taille)
        s.substring(i, min(i + taille, s.length))
    ].join(' ');

String _nir(Random r) {
  final corps = '${1 + r.nextInt(2)}${_chiffres(r, 2)}'
      '${(1 + r.nextInt(12)).toString().padLeft(2, '0')}'
      '${(1 + r.nextInt(95)).toString().padLeft(2, '0')}'
      '${_chiffres(r, 3)}${_chiffres(r, 3)}';
  final cle = (97 - int.parse(corps) % 97).toString().padLeft(2, '0');
  if (r.nextBool()) return '$corps$cle';
  return '${corps[0]} ${corps.substring(1, 3)} ${corps.substring(3, 5)} '
      '${corps.substring(5, 7)} ${corps.substring(7, 10)} '
      '${corps.substring(10)} $cle';
}

String _iban(Random r) {
  final bban = _chiffres(r, 23);
  // « FR00 » vaut 152700 une fois les lettres converties en nombres.
  final cle = (98 - (BigInt.parse('${bban}152700') % BigInt.from(97)).toInt())
      .toString()
      .padLeft(2, '0');
  final iban = 'FR$cle$bban';
  return r.nextBool() ? iban : _groupes(iban, 4);
}

String _telephone(Random r) {
  final debut = _un(r, const ['0199 00', '0261 91', '0353 01', '0639 98']);
  final n = '${debut.replaceAll(' ', '')}${_chiffres(r, 4)}';
  final paires = [for (var i = 0; i < 10; i += 2) n.substring(i, i + 2)];
  return paires.join(_un(r, const ['', ' ', '.']));
}

String _date(Random r) {
  final j = 1 + r.nextInt(28);
  final m = 1 + r.nextInt(12);
  final a = 1930 + r.nextInt(90);
  return r.nextBool()
      ? '${'$j'.padLeft(2, '0')}/${'$m'.padLeft(2, '0')}/$a'
      : '$j ${const [
          'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', //
          'août', 'septembre', 'octobre', 'novembre', 'décembre'
        ][m - 1]} $a';
}

String _nom(Random r) {
  final p = _un(r, _prenoms);
  final n = _un(r, _noms);
  return switch (r.nextInt(8)) {
    0 => 'Mme $n',
    1 => 'M. $p $n',
    2 => '$p $n',
    3 => '${n.toUpperCase()} $p',
    4 => '${p[0]}. $n',
    5 => n,
    6 => p,
    _ => '$p $n'.toLowerCase(),
  };
}

String _adresse(Random r) {
  final voie = '${1 + r.nextInt(150)} ${_un(r, _voies)}';
  final commune =
      '${(10000 + r.nextInt(89000)).toString()} ${_un(r, _communes)}';
  return switch (r.nextInt(4)) {
    0 => voie,
    1 => commune,
    2 => '$voie, $commune',
    _ => _un(r, _communes),
  };
}

String _courriel(Random r) {
  final p = _un(r, _prenoms).toLowerCase();
  final n = _un(r, _noms).toLowerCase().replaceAll(RegExp("[ ']"), '');
  return '$p${_un(r, const ['.', '_', '-', ''])}$n@example.'
      '${_un(r, const ['org', 'fr', 'com'])}';
}

/// Types de morceaux ; les noms et les mots ordinaires pèsent plus lourd.
final _morceaux = <String, (int, String Function(Random))>{
  'nom': (4, _nom),
  'établissement': (1, (r) => _un(r, _etablissements)),
  'date': (1, _date),
  'adresse': (2, _adresse),
  'courriel': (1, _courriel),
  'téléphone': (1, _telephone),
  'nir': (1, _nir),
  'iban': (1, _iban),
  'mot': (6, (r) => _un(r, _ordinaires)),
};

Map<String, Object> _phrase(Random r, int id) {
  final total = _morceaux.values.fold(0, (s, m) => s + m.$1);
  final texte = StringBuffer();
  final composition = <String>[];
  final nombre = 2 + r.nextInt(5);
  for (var i = 0; i < nombre; i++) {
    if (i > 0) {
      // L'espace reste le séparateur le plus courant (une fois sur deux).
      final sep = r.nextBool() ? 'espace' : _un(r, [..._separateurs.keys]);
      texte.write(_separateurs[sep]);
      composition.add('<$sep>');
    }
    var tirage = r.nextInt(total);
    final type = _morceaux.entries.firstWhere((e) {
      tirage -= e.value.$1;
      return tirage < 0;
    });
    // Un morceau est lui aussi coupé par la mise en page : une espace sur
    // huit, à l'intérieur, devient un autre séparateur.
    texte.write(type.value.$2(r).replaceAllMapped(
        ' ',
        (_) => r.nextInt(8) == 0
            ? _un(r, const ['\u00A0', '\u202F', '\n', '\t'])
            : ' '));
    composition.add(type.key);
  }
  texte.write('.');
  return {
    'id': id,
    'text': texte.toString(),
    'composition': composition.join(' '),
  };
}

Future<Map<String, Object>> _rejoue(int id, String texte) async {
  try {
    final r = await Ecluse.redact(texte);
    return {
      'id': id,
      'entities': [
        for (final e in r.entities) {'start': e.start, 'end': e.end}
      ],
      'restauration_fausse': Ecluse.restore(r.maskedText, r.mapping) != texte,
    };
  } catch (e) {
    // Le type seulement : un message pourrait citer le texte.
    return {
      'id': id,
      'entities': const <Object>[],
      'erreur': '${e.runtimeType}'
    };
  }
}

Future<void> main(List<String> args) async {
  if (args.length == 4 && args[0] == 'genere') {
    final nombre = int.parse(args[1]);
    final r = Random(int.parse(args[2]));
    final sortie = File(args[3]).openWrite();
    for (var i = 0; i < nombre; i++) {
      sortie.writeln(jsonEncode(_phrase(r, i)));
    }
    await sortie.close();
    return;
  }
  if (args.length == 3 && args[0] == 'rejoue') {
    final sortie = File(args[2]).openWrite();
    for (final ligne in File(args[1]).readAsLinesSync()) {
      final doc = jsonDecode(ligne) as Map<String, dynamic>;
      sortie.writeln(
          jsonEncode(await _rejoue(doc['id'] as int, doc['text'] as String)));
    }
    await sortie.close();
    return;
  }
  stderr.writeln('usage : compare_aleatoire.dart genere <nombre> <graine> '
      '<corpus> | rejoue <corpus> <prédictions>');
  exitCode = 2;
}

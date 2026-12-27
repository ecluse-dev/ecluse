import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1429 : « Élus présents : F. Zelgof, S. Quorvaux ». Personnes inventées,
/// faites de syllabes ; aucun tirage au sort.
const _debuts = ['Zel', 'Quor', 'Brav', 'Mirg', 'Dorv', 'Trus', 'Vaul', 'Pern'];
const _milieux = ['a', 'i', 'o', 'u', 'e'];
const _fins = ['gof', 'vaux', 'lin', 'mard', 'chot'];
String _nom(int i) =>
    '${_debuts[i % 8]}${_milieux[(i ~/ 8) % 5]}${_fins[(i ~/ 40) % 5]}';
String _initiale(int i) => 'FSJMPCLA'[i % 8];

const _libelles = [
  'Élus présents',
  'Membres excusés',
  'Étaient absents',
  'Les participants',
  'Autres destinataires',
  'Membres du bureau présents',
  'Conseillers absents excusés',
  '- Élues présentes',
];

/// Une liste de trois personnes sous sa [n]-ième forme.
(String, List<String>) _liste(int n) {
  final noms = [_nom(n), _nom(n + 67), _nom(n + 131)];
  final a = '${_initiale(n)}. ${noms[0]}';
  final b = '${_initiale(n + 3)}. ${noms[1]}';
  final c = '${_initiale(n + 5)}. ${noms[2]}';
  final suite = [
    '$a, $b et $c',
    '$a, $b, $c.',
    '$a ; $b ; $c',
    '$a (maire), $b (adjointe) et $c',
  ][(n ~/ 8) % 4];
  final deux = n.isEven ? ' : ' : '\u00A0: ';
  return ('${_libelles[n % 8]}$deux$suite', noms);
}

const _sansPersonne = [
  'Germes présents : E. coli, S. aureus',
  'Bactéries absentes : E. coli et S. aureus.',
  'Espèces présentes : C. difficile, P. aeruginosa',
  'Membres présents : 12, excusés : 3',
  'Les participants : voir la liste jointe.',
  'Autres destinataires : services techniques et mairie',
  'Pièces absentes : annexe A. Budget',
  'Sont présents : les deux référents',
];

void main() {
  test('200 listes neuves : 5 % au plus de noms en clair', () async {
    var clair = 0;
    for (var n = 0; n < 200; n++) {
      final (texte, noms) = _liste(n);
      final r = await Ecluse.redact(texte);
      clair += noms.where(r.maskedText.contains).length;
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    }
    expect(clair, lessThanOrEqualTo(30), reason: '$clair / 600');
  });

  test('200 listes sans personne inchangées', () async {
    for (var n = 0; n < 200; n++) {
      final texte = '${_sansPersonne[n % 8]}${n < 8 ? '' : ' (${n + 1})'}';
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });

  test('une liste de germes reste lisible', () async {
    for (final texte in [
      'Germes présents : E. Coli, C. Difficile',
      'Bactéries présentes : S. Aureus',
      'Vaccins absents : B. Hépatite',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });

  test('espace insécable autour du séparateur', () async {
    for (final sep in ['\u00A0; ', ',\u00A0', '\u202F; ', '\u00A0et\u00A0']) {
      final texte = 'Élus présents\u00A0: F. Zelgof${sep}S. Quorvaux';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains('Zelgof')), reason: texte);
      expect(r.maskedText, isNot(contains('Quorvaux')), reason: texte);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    }
  });
}

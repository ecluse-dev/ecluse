import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Trois formes qui arrêtaient la lecture d'une liste sous intitulé (P2-1907) :
/// une espace insécable dans un élément, « Aucun autre » au milieu, un nom de
/// quatre mots. Tout ce qui suivait partait en clair. Noms inventés.
const _debuts = [
  'Zor', 'Vel', 'Kerv', 'Bral', 'Quel', 'Drou', 'Malv', 'Gorz', 'Pell', 'Sarv',
  'Olm', 'Brin', 'Trev', 'Lom', 'Fray', 'Nerv', 'Aubr', 'Jast', 'Vorz',
  'Dolm' //
];
const _fins = [
  'vor', 'quet', 'andre', 'ik', 'ard', 'elin', 'osse', 'ac', 'ennec', 'uzzo' //
];

final List<String> _noms = [
  for (final d in _debuts)
    for (final f in _fins) '$d$f'
];

String _nom(int i, int decalage) => _noms[(i + decalage * 37) % _noms.length];

const _formes = <String, String>{
  'insécable, en ligne': 'Présents : Julie\u00a0{a}, {b}, {c}',
  'insécable fine, sous le titre': 'Présents :\nJulie\u202f{a}\n{b}\n{c}',
  'insécable derrière la particule': 'Résidents\n- Le\u00a0{a}\n- {b}\n- {c}',
  'insécable autour du « et »': 'Absents : {a}\u00a0et\u00a0{b}, {c}',
  'Aucun autre, en ligne': 'Présents : {a}, Aucun autre, {b}, {c}',
  'Aucun autre, sous le titre': 'Présents :\n{a}\nAucun autre\n{b}\n{c}',
  'nom de quatre mots, en ligne': 'Présents : Julie Marie Anne {a}, {b}, {c}',
  'nom de quatre mots, sous le titre':
      'Participants\nJulie Marie Anne {a}\n{b}\n{c}',
};

void main() {
  for (final forme in _formes.entries) {
    test('0 en clair sur 200 : ${forme.key}', () async {
      final enClair = <String>[];
      for (var i = 0; i < 200; i++) {
        final noms = [_nom(i, 0), _nom(i, 1), _nom(i, 2)];
        final texte = forme.value
            .replaceAll('{a}', noms[0])
            .replaceAll('{b}', noms[1])
            .replaceAll('{c}', noms[2]);
        final r = await Ecluse.redact(texte);
        if (noms.any(r.maskedText.contains)) enClair.add(r.maskedText);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
      expect(enClair, isEmpty, reason: '${enClair.length} / 200');
    });
  }

  test('la phrase qui suit la liste n’est pas avalée', () async {
    for (final texte in [
      'Présents : Zorvor, Aucun autre. Le repas Est Servi.',
      'Présents : Zorvor, Aucun autre\nLe repas est servi.',
      'Présents :\nZorvor\nAucun autre\nLe repas est servi.',
    ]) {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, endsWith(texte.substring(texte.indexOf('Le rep'))),
          reason: r.maskedText);
    }
  });

  // La lecture ajoutée ne remplace pas l'ancienne : des éléments ordinaires
  // qu'elle compte en plus ne renversent pas la majorité (principe B de P2-1858).
  test('ce que la première lecture masquait le reste', () async {
    for (final texte in [
      'Présents : Zorvor, Salon\u00a0Bleu, Atelier\u00a0Peinture',
      'Présents : Zorvor, Aucun autre, Salon Bleu, Atelier Peinture',
      'Présents : Zorvor, Compte Rendu De Nuit, Salon Bleu',
    ]) {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains('Zorvor')), reason: r.maskedText);
    }
  });
}

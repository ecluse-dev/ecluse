import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-903 : un nom composé coupé au trait d'union par une fin de ligne
/// (« Jeanne Aubert-⏎Lamy ») laissait la seconde moitié en clair. Chemin
/// `Ecluse.redact`, 200 cas, graine 42. Noms synthétiques : la moitié des
/// patronymes est fabriquée et ne figure dans aucune liste.
///
/// La coupure entre le prénom et le patronyme reste ouverte ; les témoins
/// ci-dessous gardent ce qu'une règle future ne doit pas masquer.

const _prenoms = [
  'Camille', 'Julie', 'Thomas', 'Sophie', 'Nicolas', 'Claire', 'Julien', //
  'Marie', 'Pierre', 'Laura', 'Antoine', 'Nadia', 'Lucas', 'Emma', 'Hugo',
];

const _connus = [
  'Durand', 'Moreau', 'Lambert', 'Girard', 'Fontaine', 'Mercier', //
  'Fournier', 'Chevalier', 'Perrin', 'Tessier',
];

final _rnd = Random(42);

String _fabrique() {
  const a = ['Vau', 'Bri', 'Gar', 'Pru', 'Ferr', 'Zor', 'Mal', 'Cor'];
  const b = ['lemont', 'sotte', 'mondin', 'vostel', 'andou', 'glub', 'quet'];
  return a[_rnd.nextInt(a.length)] + b[_rnd.nextInt(b.length)];
}

T _au<T>(List<T> l) => l[_rnd.nextInt(l.length)];

String _nom(int i) => i.isEven ? _au(_connus) : _fabrique();

Future<bool> _enClair(String texte, String partie) async {
  final r = await Ecluse.redact(texte);
  expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  return r.maskedText.contains(partie);
}

void main() {
  test('200 noms composés coupés au trait d’union : la suite est masquée',
      () async {
    const cadres = [
      ('Suivi assuré par Mme ', ' cette semaine.'),
      ('Le patient ', ' est sorti.'),
      ('Référente : ', '.'),
      ('Vu avec ', ', sans remarque.'),
    ];
    final fuites = <String>[];
    for (var i = 0; i < 200; i++) {
      final (avant, apres) = cadres[i % cadres.length];
      final tete = _nom(i);
      var suite = _nom(i + 1);
      while (suite == tete) {
        suite = _nom(i + 1);
      }
      final t = '$avant${_au(_prenoms)} $tete-\n$suite$apres';
      if (await _enClair(t, suite)) fuites.add(t);
    }
    expect(fuites, isEmpty, reason: '${fuites.length} / 200');
  });

  test('même coupure sur un patronyme en capitales', () async {
    for (final tete in _connus) {
      final t = 'Camille ${tete.toUpperCase()}-\nVAULEMONT ce jour.';
      expect(await _enClair(t, 'VAULEMONT'), isFalse, reason: t);
    }
  });

  // Témoins : la ligne suivante n'est pas un patronyme.
  const liaisons = ['est stable', 'et appétit', 'depuis hier', 'pour ce soir'];
  const rubriques = [
    'Humeur', 'Appétit', 'Sommeil', 'Autonomie', 'Toilette', 'Marche', //
    'Douleur', 'Tension', 'Glycémie', 'Mobilité',
  ];
  const autres = [
    'Docteur', 'Observations : rien', 'Lundi prochain', 'Prévoir un bilan', //
    'Elle va mieux', 'Cordialement', 'Infirmière', 'Julie', '- Repas pris',
  ];
  for (final (nom, avant) in [
    ('après un prénom', 'Entretien mené avec Camille\n'),
    ('après un tiret isolé', 'Entretien mené avec Camille Durand -\n'),
  ]) {
    test('témoins $nom : la ligne suivante reste lisible', () async {
      final lignes = [
        for (final r in rubriques)
          for (final l in liaisons) '$r $l',
        ...autres,
      ];
      final masques = <String>[];
      for (final ligne in lignes) {
        final t = '$avant$ligne';
        final r = await Ecluse.redact(t);
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
        // Un prénom seul est masqué pour lui-même.
        if (ligne != 'Julie' && !r.maskedText.endsWith('\n$ligne')) {
          masques.add(ligne);
        }
      }
      expect(masques, isEmpty);
    });
  }

  test('une liste de prénoms, un par ligne, ne fusionne personne', () async {
    const t = 'Présents :\nCamille\nJulie\nThomas';
    final r = await Ecluse.redact(t);
    expect(r.maskedText, 'Présents :\n[NOM_1]\n[NOM_2]\n[NOM_3]');
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
  });
}

/// P2-1898 (`agent/specs/P2-1869.md`, règles R2 puis R1) : « Zelgof : RAS »,
/// « 12 - Zelgof - RAS » sortaient en clair. Noms inventés, graine fixe.
/// Les pièges ont été écrits avant la règle.
library;

import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const _tournuresR2 = [
  '{} : RAS', '{} : nuit calme', '{} - nuit agitée', '{} RAS', //
  '- {} : a refusé le repas', '{} > RAS', '{} = RAS',
];
const _tournuresR1 = [
  '12 - {} - RAS', '12 {} : RAS', '12 | {} | RAS', '12\t{}\tRAS', //
];

const _pieges = [
  'Transit', 'Tension', 'Température', 'Douleur', 'Sommeil', 'Appétit', //
  'Peau', 'Hydratation', 'Diurèse', 'Selles', 'Moral', 'Comportement',
  'Traitement', 'Saturation', 'Glycémie', 'Mobilité', 'Alimentation',
  'Diabète', 'Cardio', 'Famille', 'Lundi', 'Nuit', 'Matin', 'Soir',
  'Entrée', 'Sortie', 'Chute', 'Pansement', 'Sonde', 'Escarre', 'Constantes',
  'Pouls', 'Fièvre', 'Toilette', 'Repas', 'Visite', 'Ergo', 'Accueil',
  'Salon', 'Taxi', 'Garage', 'Véranda', 'Buanderie', 'Gavage', 'Cantine',
  'Linge', 'Courrier', 'Tutelle', 'Bilan', 'Besançon',
];

/// Second jeu, écrit après la liste des cibles : il mesure ce qu'elle ne
/// connaît pas. Son compte est publié, pas réglé.
const _secondsPieges = [
  'Vigilance', 'Audition', 'Vision', 'Dentier', 'Lunettes', 'Prothèse', //
  'Tabac', 'Argent', 'Vêtements', 'Argile', 'Bas', 'Contention', 'Oxygène',
  'Aérosol', 'Insuline', 'Tension', 'Bandage', 'Orthèse', 'Fauteuil',
  'Matelas', 'Coussin', 'Sonnette', 'Barrières', 'Change', 'Protection',
  'Urines', 'Vomissements', 'Toux', 'Encombrement', 'Déglutition', 'Texture',
  'Régime', 'Collation', 'Goûter', 'Coucher', 'Lever', 'Sieste',
  'Déambulation', 'Fugue', 'Cris', 'Opposition', 'Refus', 'Coiffeur',
  'Podologue', 'Dentiste', 'Laboratoire', 'Radio', 'Consultation',
  'Animation', 'Blanchisserie',
];

List<String> _noms(int n) {
  final h = Random(1898);
  const debuts = ['Zel', 'Vor', 'Ker', 'Brin', 'Quor', 'Dra', 'Mel', 'Tal'];
  const milieux = ['go', 'vel', 'za', 'bri', 'nou', 'ka', 'do', 'lu'];
  const fins = ['f', 'c', 'la', 'nec', 'vat', 'din', 'rat', 'quet', 'eau'];
  String un(List<String> l) => l[h.nextInt(l.length)];
  final noms = <String>{};
  while (noms.length < n) {
    noms.add('${un(debuts)}${un(milieux)}${un(fins)}');
  }
  return noms.toList();
}

Future<String> _masque(String texte) async =>
    (await Ecluse.redact(texte)).maskedText;

void main() {
  for (final tournure in [..._tournuresR2, ..._tournuresR1]) {
    test('« $tournure » : 0 nom en clair sur 200', () async {
      final restes = <String>[];
      for (final nom in _noms(200)) {
        final sortie = await _masque(tournure.replaceFirst('{}', nom));
        if (sortie.contains(nom)) restes.add(nom);
      }
      expect(restes, isEmpty);
    });
  }

  for (final (famille, gabarits) in [
    ('R2', _tournuresR2.sublist(0, 4)),
    ('R1', _tournuresR1),
  ]) {
    test('pièges $famille : 15 % masqués au plus', () async {
      final masques = <String>[];
      for (final g in gabarits) {
        for (final mot in _pieges) {
          final t = g.replaceFirst('{}', mot);
          if (await _masque(t) != t) masques.add(t);
        }
      }
      print('$famille : ${masques.length} / ${gabarits.length * 50} $masques');
      expect(_pieges.length, 50);
      expect(masques.length, lessThanOrEqualTo(30));
    });
  }

  test('second jeu de pièges : compte publié', () async {
    var masques = 0;
    for (final g in [..._tournuresR2.sublist(0, 4), ..._tournuresR1]) {
      for (final mot in _secondsPieges) {
        if (await _masque(g.replaceFirst('{}', mot)) !=
            g.replaceFirst('{}', mot)) {
          masques++;
        }
      }
    }
    print('second jeu : $masques / 400');
    expect(_secondsPieges.length, 50);
  });

  // « Famille RAS » n'y est pas : déjà lu autrement sur main.
  test('une rubrique de dossier suivie de « RAS » reste lisible', () async {
    const rubriques = [
      'Fratrie', 'Autonomie', 'Continence', 'Tabac', 'Alcool', //
      'Pulmonaire', 'Digestif', 'Cutané', 'Rhumato', 'Uro', 'Imagerie',
      'Coeur', 'Mollets', 'Conscience', 'Aidants', 'Religion', 'Taille',
      'Divers', 'Histoire', 'Paramédical',
    ];
    for (final r in rubriques) {
      for (final t in ['$r RAS', '$r : RAS', '$r  RAS']) {
        expect(await _masque(t), t);
      }
    }
  });

  test('ailleurs qu’en tête de ligne, ou sans état de la liste : rien',
      () async {
    for (final t in [
      'La douleur : nuit calme.',
      '12 - Zelgof - kinésithérapie',
      'Zelgof : à revoir',
      'TRANSMISSIONS : RAS',
    ]) {
      expect(await _masque(t), t);
    }
  });

  test('plusieurs lignes : chacune est lue, la restauration est exacte',
      () async {
    const t = 'Zelgof : RAS\r\n12 - Vorzec - nuit calme\n- Kerdin : a refusé';
    final r = await Ecluse.redact(t);
    expect(r.maskedText, isNot(anyOf(contains('Zelgof'), contains('Vorzec'))));
    expect(r.maskedText, isNot(contains('Kerdin')));
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
  });

  test('étiquettes, objets et soins de la sonde restent lisibles', () async {
    for (final mot in [
      'Commune', 'Imprimante', 'Ascenseur', 'Portail', 'Frigo',
      'Congélateur', //
      'Tabac', 'Orthèse', 'Sonnette', 'Podologue', 'Cathéter', 'Stomie',
      'Trachéo', 'Nycthémère', 'Point', 'Divers', 'Pâques', 'Escalier', 'Cour',
      'Pédopsychiatrie', 'Belote', 'Pétanque',
    ]) {
      for (final t in ['$mot : RAS', '$mot RAS', '12 - $mot - RAS']) {
        expect(await _masque(t), t);
      }
    }
  });
}

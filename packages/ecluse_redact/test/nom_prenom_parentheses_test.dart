import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1292 : « QUORVAUX (Karim) », « Karim (Quorvaux) » — le patronyme partait
/// en clair. Personnes inventées, tirage à graine fixe.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  const prenoms = [
    'Karim', 'Sophie', 'Julie', 'Marc', 'Léa', 'Nadia', 'Thomas', 'Amina', //
    'Paul', 'Claire', 'Hugo', 'Chloé', 'Jean-Marc',
  ];
  const courants = [
    'Perrin', 'Martin', 'Petit', 'Moreau', 'Fontaine', 'Mercier', 'Blanc', //
    'Roux', 'Chevalier', 'Boulanger', 'Berger', 'Meunier', 'Rivière', 'Fabre',
  ];
  const tetes = ['Qu', 'Br', 'Stel', 'Pru', 'Vau', 'Gar', 'Aub', 'Ker', 'Tal'];
  const milieux = ['or', 'il', 'uve', 'el', 'an', 'ou', 'am', 'ir'];
  const fins = ['vaux', 'mont', 'din', 'nel', 'stel', 'quin', 'zat', 'drec'];

  test('200 formes inventées : le patronyme est masqué', () async {
    final r = Random(1292);
    String tire(List<String> l) => l[r.nextInt(l.length)];
    var enClair = 0;
    for (var i = 0; i < 200; i++) {
      final nom = i.isEven
          ? tire(courants)
          : '${tire(tetes)}${tire(milieux)}${tire(fins)}';
      final p = tire(prenoms);
      final (ecrit, phrase) = switch (i % 5) {
        0 => (nom, '$nom ($p) assure le transport.'),
        1 => (nom, 'Vu $nom ($p) ce matin.'),
        2 => (nom, '$p ($nom) assure le transport.'),
        3 => (
            nom.toUpperCase(),
            '${nom.toUpperCase()} ($p) assure le transport.'
          ),
        _ => (nom, '- $nom ($p)\n- absent'),
      };
      if ((await masque(phrase)).contains(ecrit)) enClair++;
    }
    expect(enClair, lessThanOrEqualTo(10), reason: '5 % de 200 au plus');
  });

  test('témoins : sans prénom connu, ou chose devant un prénom', () async {
    const dehors = [
      'Doliprane', 'Atelier', 'Transfert', 'Réunion', 'Cuisine', 'Repas', //
      'Bilan', 'Pansement', 'Sortie', 'Entretien',
    ];
    const dedans = [
      'Sanofi', 'Cuisine', 'Besançon', 'Biogaran', 'Dijon', 'Ouest', 'RDC', //
      'EHPAD', 'ARS', 'report',
    ];
    var changes = 0;
    for (var i = 0; i < 200; i++) {
      final t = '${dehors[i % 10]} (${dedans[(i ~/ 10) % 10]}) ce matin.';
      if (await masque(t) != t) changes++;
    }
    expect(changes, lessThanOrEqualTo(4), reason: '2 % de 200 au plus');
  });

  test('derrière un prénom, une parenthèse qui n’est pas un nom reste',
      () async {
    for (final (t, reste) in [
      ('Julie (Besançon) viendra.', 'Besançon'),
      ('Karim (RDC) arrive.', 'RDC'),
      ('Karim (Référent) présent.', 'Référent'),
      ('Julie (Psychologue) en congé.', 'Psychologue'),
      ('Sophie Martin (Cuisine) absente.', 'Cuisine'),
      ('Site de Besançon (Karim) fermé.', 'Besançon'),
    ]) {
      expect(await masque(t), contains(reste), reason: t);
    }
  });

  test('particules, deux patronymes, et reprise du patronyme seul', () async {
    for (final t in [
      'Le Gall (Paul) est venu.',
      'de Fabre (Paul) est venu.',
      'Stelmont Quorvaux (Paul) est venu.',
      'Quorvaux (Jean-Marc) est venu.',
      'Karim (Le Quorvaux) est venu.',
    ]) {
      final s = await masque(t);
      for (final mot in ['Gall', 'Fabre', 'Stelmont', 'Quorvaux']) {
        expect(s, isNot(contains(mot)), reason: t);
      }
      expect(s, endsWith(' est venu.'), reason: t);
    }
    expect(await masque('Quorvaux (Karim) est là. Voir Quorvaux demain.'),
        isNot(contains('Quorvaux')));
  });

  test('limite : un prénom absent des listes laisse la forme en clair',
      () async {
    expect(await masque('Quorvaux (Priyan) assure le transport.'),
        contains('Quorvaux (Priyan)'));
  });
}

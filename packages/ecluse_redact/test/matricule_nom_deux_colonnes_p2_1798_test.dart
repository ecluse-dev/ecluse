import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1798 : une ligne « Étiquette ; valeur » seule laissait le matricule et le
/// nom en clair derrière « ; » et « | ». Données inventées.
void main() {
  Future<String> masque(String t) async {
    final r = await Ecluse.redact(t);
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
    return r.maskedText;
  }

  const debuts = ['Zel', 'Quor', 'Tal', 'Mor', 'Vau', 'Bri', 'Fer', 'Per'];
  const fins = ['gof', 'vaux', 'nedon', 'drin', 'semotte', 'russet', 'zuc'];

  for (final sep in [';', ' ; ', '|', ' | ']) {
    test('200 matricules et 200 noms masqués derrière « $sep »', () async {
      final r = Random(1798);
      for (var i = 0; i < 200; i++) {
        final matricule = '${100000 + r.nextInt(900000)}';
        final nom = '${debuts[r.nextInt(debuts.length)]}'
            '${fins[r.nextInt(fins.length)]}';
        expect(await masque('Matricule$sep$matricule'),
            isNot(contains(matricule)));
        expect(await masque('Nom$sep$nom'), isNot(contains(nom)));
      }
    });
  }

  test('variantes de libellé et de ligne', () async {
    for (final t in [
      'N° matricule;A48213',
      'Matricule agent;48213',
      '| Matricule | 48213 |',
      'Matricule;48213;\r\n',
      'Fiche\nMatricule;48213\nSuite',
    ]) {
      expect(await masque(t), isNot(contains('48213')), reason: t);
    }
    for (final t in [
      'Nom de famille;Zelgof',
      'Nom d’usage;Zelgof',
      'NOM;ZELGOF\n',
      'Nom;Zelgof;',
      'Nom;de Quorvaux',
    ]) {
      final m = await masque(t);
      expect(m.toLowerCase(), isNot(contains('zelgof')), reason: t);
      expect(m, isNot(contains('Quorvaux')), reason: t);
    }
  });

  test('« Nom » puis « Matricule », une ligne chacun : les deux masqués',
      () async {
    for (final t in [
      'Nom;Zelgof\nMatricule;48213',
      'Matricule;48213\nNom;Zelgof',
    ]) {
      final m = await masque(t);
      expect(m, isNot(contains('Zelgof')), reason: t);
      expect(m, isNot(contains('48213')), reason: t);
    }
  });

  test('un tableau sous « Nom » garde la lecture d’avant, en-tête compris',
      () async {
    expect(await masque('Nom;Quantité\nGants;12\nMasques;40'),
        'Nom;Quantité\n[NOM_1];12\n[NOM_2];40');
  });

  test('une date derrière « Matricule » n’est pas lue comme un matricule',
      () async {
    expect(await masque('Matricule;12/03/2026'), contains('12/03/2026'));
  });

  test('un mot inconnu est lu comme entre deux barres', () async {
    // Coût écrit dans LIMITES.md : « Prix » est masqué, comme « | Nom | Prix | ».
    for (final v in ['Prix', 'Stock', 'Lever']) {
      expect(await masque('Nom;$v'), 'Nom;[NOM_1]');
      expect(await masque('| Nom | $v |'), '| Nom | [NOM_1] |');
    }
  });

  test('en-têtes et matériel inchangés', () async {
    for (final t in [
      'Nom;Quantité',
      'Nom | Quantité',
      'Nom;Désignation',
      'Nom;Référence',
      'Nom;Prénom',
      'Nom;Poste occupé',
      'Nom;Article',
      'Nom;Surnom',
      'Nom;Paracétamol',
      'Nom;Cuisine',
      'Nom;inconnu',
      'Nom;Néant',
      'Nom;Oui',
      'Nom;12',
      'Article;Quantité\nGants;12\nMasques;40',
      'Matricule;Service',
      'Matricule;à créer',
      'Le matricule ; voir 2026 plus bas.',
    ]) {
      expect(await masque(t), t);
    }
  });
}

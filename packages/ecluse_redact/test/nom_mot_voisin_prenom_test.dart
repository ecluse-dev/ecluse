import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-990 : trois formes où le mot voisin d'un prénom, ou « Noël » seul, était
/// masqué sans désigner personne (mesure P2-981, règle 1). Noms inventés.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  group('Noël, la fête, reste lisible', () {
    for (final t in [
      'Le secrétariat sera fermé entre Noël et le jour de l\'an.',
      'ENTRE NOËL ET LE NOUVEL AN, ÉQUIPE RÉDUITE.',
      'Deux véhicules réservés pour le marché de Noël, départ à 13 h 30.',
      'CONGÉS DE NOËL : PRIORITÉ À CEUX QUI ONT TRAVAILLÉ.',
      'Les vacances de Noël approchent.',
      'Décorations des fêtes de Noël rangées.',
      'La veille de Noel, deux agents.',
    ]) {
      test(t, () async => expect(await masque(t), t));
    }
  });

  group('une personne prénommée Noël reste masquée', () {
    for (final (t, nom) in [
      ('Voir Noël Quorvaux demain.', 'Quorvaux'),
      ('Les congés de Noël Quorvaux sont posés.', 'Noël'),
      ('LES CONGÉS DE NOËL QUORVAUX SONT POSÉS.', 'QUORVAUX'),
      ('Le frère de Noël passera.', 'Noël'),
      ('Donner à Noël son traitement.', 'Noël'),
      ('Sortie entre Noël et Germaine.', 'Noël'),
      ('Marie-Noël est absente.', 'Marie-Noël'),
      ('Le jour de Marie-Noël Quorvaux.', 'Marie-Noël'),
    ]) {
      test(t, () async => expect(await masque(t), isNot(contains(nom))));
    }
  });

  group('cellule d\'étiquette devant une tabulation', () {
    test('le libellé reste, le nom part', () async {
      expect(
        await masque('Toilette\tGermaine Sivignon\tfaite\n'
            'Toilette\tRaoul Espinasse\tà refaire'),
        'Toilette\t[NOM_1]\tfaite\nToilette\t[NOM_2]\tà refaire',
      );
      expect(await masque('REPAS\tGermaine\tpris'), 'REPAS\t[NOM_1]\tpris');
    });

    test('un autre mot devant la tabulation reste masqué', () async {
      for (final t in [
        'Quorvaux\tGermaine\tInfirmière',
        'BAIN\tMarie\tpris',
      ]) {
        final r = await masque(t);
        expect(r, isNot(contains(t.split('\t').first)), reason: t);
      }
    });

    test('sans tabulation, rien ne change', () async {
      expect(await masque('Toilette Germaine faite.'), '[NOM_1] faite.');
    });
  });

  group('préposition en tête', () {
    for (final (t, attendu) in [
      (
        'Selon Didier Poulmarch, les factures sont prêtes.',
        'Selon [NOM_1], les factures sont prêtes.'
      ),
      ('Avec Paul nous partons.', 'Avec [NOM_1] nous partons.'),
      ('Fait. Pour Germaine, voir demain.', 'Fait. Pour [NOM_1], voir demain.'),
      (
        'RETOUR DE CONSULTATION POUR LUCETTE D\'ARGENCOURT.',
        'RETOUR DE CONSULTATION POUR [NOM_1].'
      ),
      ('SELON DIDIER POULMARCH.', 'SELON [NOM_1].'),
    ]) {
      test(t, () async => expect(await masque(t), attendu));
    }

    test('là où la préposition peut être un patronyme, elle reste masquée',
        () async {
      for (final (t, mot) in [
        ('Appeler Pour Marie demain.', 'Pour'),
        ('POUR MARIE', 'POUR'),
        ('- POUR MARIE, chambre 3', 'POUR'),
        ('POUR Marie', 'POUR'),
      ]) {
        expect(await masque(t), isNot(contains(mot)), reason: t);
      }
    });
  });
}

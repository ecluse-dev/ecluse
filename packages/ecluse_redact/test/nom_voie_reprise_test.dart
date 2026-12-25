import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1106 : un nom masqué derrière « Nom : », « Sa fille », « née » ou une
/// signature d'un mot partait en clair dans la pièce suivante du dossier.
/// Noms inventés, sans aléa.
void main() {
  const debuts = [
    'Vaur', 'Quen', 'Tall', 'Morv', 'Briss', 'Gaudr', 'Pelv', 'Drouv', //
    'Scarm', 'Holvr',
  ];
  const fins = [
    'elec', 'ardin', 'ivet', 'anec', 'elot', 'oux', 'imard', 'ennec', //
    'obin', 'uchet', 'ardeau', 'ignol', 'aquet', 'erlin', 'ombay', 'izot',
    'uret', 'aveau', 'elmet', 'orzec',
  ];
  final noms = [
    for (final d in debuts)
      for (final f in fins) '$d$f',
  ];

  const voies = <String, String>{
    'parenté': 'Sa fille {N} est venue hier.',
    'née': 'Mme Odile Verdellet née {N} est arrivée hier.',
    'formulaire': 'Nom : {N}\nChambre : 12',
    'formulaire avec prénom': 'Nom : {N}\nPrénom : Odile\nChambre : 12',
    'signature': 'Merci pour votre retour.\n\nCordialement,\n{N}',
  };

  const avant = 'Compte rendu du Service de Nuit. La Chambre Douze reste '
      'calme. Le Repas du soir est servi à l’Étage.';
  const apres = 'Le Point sera fait Mardi avec l’Équipe.';
  String entoure(String t, {required bool longue}) =>
      longue ? '$avant\n\n$t\n\n$apres' : t;

  Future<String> seconde(String premiere, String suite) async {
    final dossier = Dossier();
    await Ecluse.redact(premiere, dossier: dossier);
    return (await Ecluse.redact(suite, dossier: dossier)).maskedText;
  }

  for (final voie in voies.entries) {
    for (final longue in [false, true]) {
      test(
          '${voie.key}, pièce ${longue ? 'longue' : 'courte'} : 200 noms, '
          'aucun en clair dans la pièce suivante', () async {
        final enClair = <String>[];
        for (final nom in noms) {
          final masque = await seconde(
              entoure(voie.value.replaceAll('{N}', nom), longue: longue),
              'Nous avons revu $nom ce matin.');
          if (masque.contains(nom)) enClair.add(nom);
        }
        expect(enClair, isEmpty);
      });
    }
  }

  const courants = [
    'absent', 'agité', 'calme', 'confus', 'douloureux', 'épuisé', 'fatigué', //
    'fébrile', 'stable', 'souriant', 'triste', 'opposant', 'somnolent',
    'refuse', 'bien', 'médecin', 'infirmier', 'juge', 'cardiologue',
    'kinésithérapeute', 'psychologue', 'éducateur', 'veilleur', 'cuisinier',
    'secrétaire', 'pharmacien', 'brancardier', 'animateur', 'comptable',
    'directeur', 'repas', 'déjeuner', 'dîner', 'goûter', 'soupe', 'compote',
    'purée', 'yaourt', 'pain', 'café', 'tisane', 'dessert', 'potage',
    'collation', 'eau', 'lever', 'coucher', 'marcher', 'manger', 'boire',
    'dormir', 'sortir', 'appeler', 'prévenir', 'surveiller', 'noter',
    'classer', 'signer', 'envoyer', 'attendre',
  ];

  for (final voie in voies.entries) {
    test('${voie.key} : les 60 mots courants de P2-1103 ne sont pas repris',
        () async {
      final repris = <String>[];
      for (final mot in courants) {
        final maj = '${mot[0].toUpperCase()}${mot.substring(1)}';
        for (final longue in [false, true]) {
          final premiere =
              entoure(voie.value.replaceAll('{N}', maj), longue: longue);
          final suite = 'Nous avons parlé de $maj et de $mot ce matin.';
          final sans = (await Ecluse.redact(suite)).maskedText;
          if (await seconde(premiere, suite) != sans) repris.add(mot);
        }
      }
      expect(repris, isEmpty);
    });

    test('${voie.key} : « Il ne faut pas la lever » reste intact', () async {
      const fixe = 'Il ne faut pas la lever, très bien, toujours elle. '
          'NE PAS LEVER.';
      for (final mot in ['Quorvaux', 'Bien', 'Lever', 'Toujours', 'Pas']) {
        expect(await seconde(voie.value.replaceAll('{N}', mot), fixe), fixe,
            reason: mot);
      }
    });
  }

  test('un nom ainsi appris n’est repris qu’avec sa capitale', () async {
    expect(await seconde('Nom : Quorvaux\nChambre : 12', 'quorvaux et rien.'),
        'quorvaux et rien.');
  });
}

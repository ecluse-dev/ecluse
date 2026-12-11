import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Voie en minuscules devant un type d'établissement (P2-521) : « 12 rue de la
/// clinique Pasteur » restait entièrement en clair sur `main`, alors que la même
/// voie suivie d'un code postal était masquée. Mesure de départ : les 24 phrases
/// de `adresses` ci-dessous, 0 masquée avant la règle.
///
/// Noms de voies et d'établissements fictifs ou publics, aucune donnée réelle.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  /// (voie complète, texte qui l'entoure avec `§` à la place de la voie).
  const adresses = <(String, String)>[
    ('12 rue de la clinique Pasteur', 'Elle habite § à Vesoul.'),
    ("3 avenue de l'hôpital Nord", 'Il vit au §, merci.'),
    ("8 rue de l'hôpital Bellevue", 'Courrier au §.'),
    ('25 boulevard de la clinique Saint-Joseph', 'Adresse : §'),
    ('4 chemin du foyer Les Tilleuls', 'Domicile : §.'),
    ('7 rue de la clinique Pasteur', 'Elle demeure §, au calme.'),
    ('15 impasse de la résidence Les Glycines', 'Retour prévu au §.'),
    ('2 place du centre hospitalier Nord', 'Rendez-vous au § demain.'),
    (
      '9 allée de la maison de retraite Bellevue',
      'Elle réside au § depuis mai.'
    ),
    ('31 route de la clinique Saint-Exupéry', 'Livraison : §'),
    ("5 rue de l'institut Pasteur", 'Il habite §.'),
    ('18 avenue du lycée Jean Moulin', 'Courrier à envoyer au §.'),
    ('6 quai de la clinique Les Mésanges', 'Dossier remis au §.'),
    ('44 rue du foyer Bellevue', 'Adresse du patient : §.'),
    ('1 bd de la clinique Pasteur', 'Domicile § (à confirmer).'),
    ('27, rue de la clinique Pasteur', 'Elle vit au §.'),
    ('12 bis rue de la clinique Pasteur', 'Transmis au §.'),
    ('3 rue de la CLINIQUE Pasteur', 'Il demeure §.'),
    ('10 rue de la clinique PASTEUR', 'Il demeure §.'),
    ('21 avenue de la résidence Saint-Louis', 'Habite §, seule.'),
    ('14 chemin de la clinique Les Cerisiers', 'Retrait au § lundi.'),
    ("30 rue de l'hôpital Saint-Jacques", 'Courrier : §'),
    ("2 route de l'hôpital Bellevue Nord", 'Domicile : §.'),
    ('16 cours de la clinique Pasteur', 'Elle logeait au §.'),
  ];

  group('voie en minuscules devant un type d\'établissement', () {
    for (final (voie, cadre) in adresses) {
      test(voie, () async {
        final attendu = cadre.replaceAll('§', '[ADRESSE_1]');
        // Seule la voie disparaît, en entier : le cadre reste tel quel.
        expect(await masque(cadre.replaceAll('§', voie)), attendu);
        final sortie = await masque(cadre.replaceAll('§', voie));
        expect(sortie, isNot(contains('Pasteur')));
        expect(sortie, isNot(contains('Tilleuls')));
      });
    }

    test('la voie est masquée en entier, jusqu\'au dernier mot du nom',
        () async {
      expect(await masque('Il vit au 3 avenue de l\'hôpital Nord, merci.'),
          'Il vit au [ADRESSE_1], merci.');
      expect(
          await masque('Elle habite 12 rue de la clinique Pasteur à Vesoul.'),
          'Elle habite [ADRESSE_1] à Vesoul.');
    });
  });

  group('ce que la règle ne lit pas (formes laissées à l\'état de main)', () {
    final intacts = <String>[
      'Le 12 rue de l\'hôpital est fermé.',
      'Prendre la rue de la clinique Pasteur.',
      "Rendez-vous à l'hôpital Nord demain.",
      'Chambre 12 de la clinique est libre.',
      'Il y a 3 places dans la clinique le matin.',
      '12 rue de la clinique est fermée.',
      'Le 5 rue du foyer, ouvert.',
    ];
    for (final t in intacts) {
      test(t, () async {
        expect(await masque(t), isNot(contains('[ADRESSE_')));
      });
    }
  });

  test('avec un code postal, la voie reste masquée comme avant la règle',
      () async {
    expect(await masque('12 rue de la clinique Pasteur, 70000 Vesoul'),
        '[ADRESSE_1]');
  });

  test('un nom voisin de la voie reste masqué', () async {
    expect(
        await masque('Mme Claire Varlot demeure 7 rue de la clinique Pasteur.'),
        '[NOM_1] demeure [ADRESSE_1].');
  });

  group('un nom qui suit la voie reste masqué (contrôle de P2-521)', () {
    // Sur `main`, ces noms sont masqués par le détecteur de noms. Une adresse
    // qui prenait le premier mot d'un nom de trois mots faisait écarter le nom
    // entier : « Marc Belier », « Nadia Verdot » restaient en clair.
    final cas = <(String, List<String>)>[
      (
        'Adresse : 15 impasse de la clinique Pasteur Marc Belier',
        ['Marc', 'Belier']
      ),
      (
        'Adresse : 15 impasse de la clinique Pasteur M. Marc Belier',
        ['Marc', 'Belier']
      ),
      (
        'Adresse : 15 impasse de la résidence Les Glycines Nadia Verdot',
        ['Nadia', 'Verdot']
      ),
      (
        'Adresse : 15 impasse de la résidence Les Glycines Mme Nadia Verdot',
        ['Nadia', 'Verdot']
      ),
      (
        'Adresse : 15 impasse de la résidence Les Glycines Mme Verdot',
        ['Verdot']
      ),
      (
        'Domicile : 4 chemin du foyer Les Tilleuls, Julien Carnot (fils).',
        ['Julien', 'Carnot']
      ),
    ];
    for (final (texte, mots) in cas) {
      test(texte, () async {
        final sortie = await masque(texte);
        for (final m in mots) {
          expect(sortie, isNot(contains(m)), reason: sortie);
        }
      });
    }
  });

  test('deux voies de ce type dans un même texte : deux adresses', () async {
    expect(
        await masque('De 12 rue de la clinique Pasteur à 3 avenue de '
            "l'hôpital Nord."),
        'De [ADRESSE_1] à [ADRESSE_2].');
  });
}

/// P2-1149 (décision 306) : « boulevard Pasteur », « réside à Nancy » : une
/// voie ou une commune n'est pas une personne. Phrases et noms inventés.
library;

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const voiesSures = ['rue', 'boulevard', 'avenue', 'impasse'];
const voiesAmbigues = ['allée', 'chemin', 'place', 'cours', 'quai'];

/// Prénoms rares de la table INSEE, absents de la liste écrite à la main : ce
/// sont ceux que la règle de P2-1009 lit seule. Ceux de la liste (« Marie »,
/// « Kevin », « Florence ») relèvent de `NameDetector`, inchangé ici.
const nomsDeVoie = ['Pasteur', 'Yaroslav', 'Richelieu', 'Turenne', 'Mirabeau'];

const communes = [
  'Nancy', 'Rohan', 'Alban', 'Aubin', 'Lucy', //
  'Clermont', 'Lourdes', 'Prince', 'Landry', 'Marin', //
];

const residences = [
  'Il habite à {}.',
  'Elle réside à {} depuis mars.',
  'Il est né à {} en mai.',
  'Elle est domiciliée à {}.',
  'Il vit à {} avec sa fille.',
  'Il est chirurgien à {}.',
  'Vu avec son médecin, dermatologue à {}, ce matin.',
];

/// 205 phrases « type de voie + nom ».
final phrasesDeVoie = [
  for (final n in nomsDeVoie) ...[
    for (final v in voiesSures) ...[
      'Il habite $v $n.',
      'La pharmacie $v $n est ouverte.',
      'Rendez-vous $v $n à midi.',
      'Il demeure au 3 $v $n depuis mars.',
      'Courrier envoyé $v $n, sans réponse.',
    ],
    for (final v in voiesAmbigues) ...[
      'Il habite $v $n.',
      'Elle réside à la $v $n depuis mai.',
      'Il vit $v $n avec son fils.',
      'Elle est domiciliée $v $n.',
    ],
    'Il demeure au 3 de la rue $n depuis mars.',
  ],
];

/// 140 phrases « à + commune ».
final phrasesDeCommune = [
  for (final c in communes)
    for (final forme in residences) ...[
      forme.replaceFirst('{}', c),
      'Madame Brelard est là. ${forme.replaceFirst('{}', c)}',
    ],
];

/// Des personnes là où la forme ressemble : elles restent masquées.
const personnes = [
  ('Nous en avons parlé à Nancy.', 'Nancy'),
  ('Appel passé à Lorraine ce matin.', 'Lorraine'),
  ('Le résident demande à Nancy un verre.', 'Nancy'),
  ('Dans la rue Yaroslav crie.', 'Yaroslav'),
  ('Depuis la rue Yaroslav appelle sa mère.', 'Yaroslav'),
  ('Il a pris à sa place Yaroslav.', 'Yaroslav'),
  ('Toujours en cours Yaroslav s’agite.', 'Yaroslav'),
  ('Dans la cour rue Yaroslav pleure.', 'Yaroslav'),
  ('Il habite chez Nancy.', 'Nancy'),
  ('Il habite à côté de Nancy.', 'Nancy'),
  ('Il a présenté l’infirmière à Nancy.', 'Nancy'),
  ('Le médecin demande à Nancy de venir.', 'Nancy'),
];

void main() {
  Future<RedactResult> lire(String t) => Ecluse.redact(t);

  for (final (nom, phrases) in [
    ('voie', phrasesDeVoie),
    ('commune', phrasesDeCommune),
  ]) {
    test('200 phrases, $nom : aucune typée NOM, le lieu reste lisible',
        () async {
      expect(phrases.length, greaterThanOrEqualTo(100));
      final fautes = <String>[];
      for (final p in phrases) {
        final m = (await lire(p)).maskedText;
        final lieux = nom == 'voie' ? nomsDeVoie : communes;
        final lieu = lieux.lastWhere((l) => RegExp('\\b$l\\b').hasMatch(p));
        if (!m.contains(lieu) && !m.contains('[ADRESSE_')) {
          fautes.add('$p -> $m');
        }
      }
      expect(fautes, isEmpty);
      expect(
          [for (final p in phrases) ...(await Ecluse.detect(p))]
              .where((e) =>
                  e.type == EntityType.nom && !e.value.contains('Brelard'))
              .map((e) => e.value),
          isEmpty);
    });
  }

  for (final (texte, personne) in personnes) {
    test('une personne reste masquée : $texte', () async {
      expect((await lire(texte)).maskedText, isNot(contains(personne)));
    });
  }
}

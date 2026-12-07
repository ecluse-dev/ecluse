import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-427 (décision 76) : patronymes envoyés en clair par `Ecluse.redact`,
/// mesurés par P2-426 sur le corpus étendu. Trois familles : énumération
/// (« MAS, BRUNET sont venus »), mention coupée par un sigle d'établissement
/// ou une particule en capitales (« Mme Claire MAS », « Claire DE FABRE »),
/// prénom composé sans trait d'union (« Anne Marie MAS »). Textes
/// synthétiques. Les témoins du bas fixent ce qui ne doit pas bouger : un
/// établissement, un mot courant ou une commune voisine d'un patronyme reste
/// lisible (décision 59).
void main() {
  // (texte, mots qui ne doivent plus apparaître dans le texte masqué)
  const fuites = <(String, List<String>)>[
    // Énumérations.
    ('Nadia FABRE est venue. FABRE, COSTA sont venus.', ['FABRE', 'COSTA']),
    ('Hélène Mas est venue. Mas, Marchand sont venus.', ['Mas', 'Marchand']),
    (
      'Camille MAS est venue. MAS, BRUNET et VERDIER sont venus. '
          'Pierre BRUNET revient. BRUNET part.',
      ['MAS', 'BRUNET', 'VERDIER']
    ),
    (
      'Mme Chauvet et Juliette Delorme sont venues. '
          'Delorme, Chauvet et Costa sont cités.',
      ['Delorme', 'Chauvet', 'Costa']
    ),
    // Mention coupée par un sigle d'établissement.
    ('Mme Hélène MAS est venu.', ['MAS', 'Hélène']),
    ('Dr Bastien MAS est venu. MAS, Bastien est suivi.', ['MAS', 'Bastien']),
    // Mention coupée par une particule en capitales.
    ('Claire DE FABRE est venue.', ['FABRE', 'Claire']),
    ('Claire LE GALL est venue.', ['GALL', 'Claire']),
    (
      'Camille DE FABRE est venue. DE FABRE, Antoine est suivie.',
      ['FABRE', 'Camille', 'Antoine']
    ),
    // Prénom composé sans trait d'union.
    ('Anne Marie MAS est venue. MAS, Anne Marie est suivie.', ['MAS']),
    ('Jean Pierre Delorme est venue.', ['Delorme', 'Jean', 'Pierre']),
    ('Pierre Yves Aubry est venue. Aubry, Pierre Yves est suivie.', ['Aubry']),
  ];

  for (final (texte, mots) in fuites) {
    test('masqué : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      for (final m in mots) {
        expect(r.maskedText, isNot(contains(m)), reason: r.maskedText);
      }
      // Invariant 3 : restauration exacte, valeurs aux positions d'origine.
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      for (final e in r.entities) {
        expect(texte.substring(e.start, e.end), e.value);
      }
    });
  }

  // (texte, extraits qui doivent rester lisibles). Verts sur `main` : écrits
  // avant la correction pour fixer le voisinage (décision 59).
  const temoins = <(String, List<String>)>[
    // Sigle d'établissement : jamais pris pour un patronyme sans prénom.
    (
      'Structures : ESAT, Foyer, MAS, SAVS à contacter.',
      ['ESAT, Foyer, MAS, SAVS']
    ),
    ('Le patient est suivi à la MAS, ESAT, Foyer.', ['MAS, ESAT, Foyer']),
    // Sigle suivi d'un nom d'établissement : reste un établissement.
    ('Mme Claire MAS dépend de la MAS Pierre angulaire.', ['angulaire']),
    ('Mme Claire MAS des Tilleuls', ['[ETABLISSEMENT_1]']),
    ('Mme Claire, MAS Pierre angulaire accueille.', ['[ETABLISSEMENT_1]']),
    (
      'Claire MAS est venue. Elle dépend de la MAS des Tilleuls.',
      ['[ETABLISSEMENT_1]']
    ),
    (
      'Claire MAS est venue. Structures : ESAT, Foyer, MAS, SAVS à contacter.',
      ['SAVS à contacter']
    ),
    ('Claire MAS est venue. MAS, ESAT et Foyer fermeront.', ['ESAT et Foyer']),
    // Particules en minuscules dans une phrase ordinaire.
    (
      'Il parle de le gall et de de fabre dans la phrase.',
      ['le gall et de de fabre']
    ),
    (
      'Claire est venue de la ville du Mans avec le Gall.',
      ['de la ville du Mans']
    ),
    // Commune « SAINT JEAN DE LA RUELLE » : l'adresse reste entière (garde de
    // couverture de P2-427).
    (
      'Courrier à adresser à :\n45294 SAINT JEAN DE LA RUELLE\nMerci.',
      ['[ADRESSE_1]']
    ),
    (
      'Courrier à adresser à :\n12 chemin des Vignes\n45311 SAINT JEAN DE LA RUELLE\nMerci.',
      ['[ADRESSE_1]\nMerci']
    ),
    // Communes, mots courants et organismes voisins d'une énumération.
    (
      'Claire Martin et Paul sont venus. Martin, Paris et Lyon sont cités.',
      ['Paris et Lyon']
    ),
    ('Claire Martin est venue. Martin et Associés ont écrit.', ['Associés']),
    ('Claire Martin est venue. Martin, Merci de venir.', ['Merci']),
    // Prénoms composés : deux prénoms seuls restent deux prénoms.
    ('Marie Claire est venue avec Paul Henri.', ['est venue avec']),
  ];

  for (final (texte, gardes) in temoins) {
    test('témoin inchangé : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      for (final g in gardes) {
        expect(r.maskedText, contains(g), reason: r.maskedText);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }
}

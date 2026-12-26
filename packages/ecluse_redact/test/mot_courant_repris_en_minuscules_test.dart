import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';
import 'package:ecluse_redact/src/drapeaux.dart';

/// P2-1196 (décision 312) : un patronyme homonyme d'un mot courant reste
/// lisible en minuscules dans deux tournures seulement (sujet et verbe,
/// déterminant accordé suivi d'un nom de chose). Textes inventés.
void main() {
  Future<String> memePiece(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  Future<String> pieceSuivante(String premiere, String suite) async {
    final dossier = Dossier();
    await Ecluse.redact(premiere, dossier: dossier);
    final r = await Ecluse.redact(suite, dossier: dossier);
    dossier.fermer();
    return r.maskedText;
  }

  const lisibles = {
    'Petit': [
      'Il a eu un petit malaise.',
      'Le petit déjeuner est servi.',
    ],
    'Porte': ['Il porte ses lunettes.', 'Il trouve une porte fermée.'],
    'Grand': ['Il dort dans le grand lit.'],
    'Court': ['Il dort après un court moment.'],
  };

  test('le mot courant reste lisible, même pièce et pièce suivante', () async {
    for (final e in lisibles.entries) {
      for (final phrase in e.value) {
        final premiere = 'Mme ${e.key} est arrivée.';
        expect(await memePiece('$premiere $phrase'), contains(phrase),
            reason: phrase);
        expect(await pieceSuivante(premiere, phrase), phrase, reason: phrase);
      }
    }
  });

  // Les quatre voies relevées par la sonde de #1758 : le mot reste masqué.
  const masques = {
    'Petit': [
      // Déterminant qui ne s'accorde pas.
      'La petit est agitée.',
      'Les petit sont venus.',
      // Fin de proposition, ou devant un verbe.
      'Vu le petit.',
      'Vu le petit ce matin.',
      'Le soir, le petit a chuté.',
      'Fille : la petit',
      'Accompagnant : mon petit',
      // Suivant inconnu, ou qui ferait lire un verbe.
      'Vu le petit pas levé.',
      'Vu le petit peu après.',
      'Le petit lit le journal.',
      'Vu la petit Sophie ce matin.',
    ],
    'Berger': ['Son berger est venu.', 'Chez les berger.'],
    'Court': ['Signataire : lui court, sa femme absente.'],
    'Marchand': ['Son tuteur est marchand.'],
    'Fort': ['On fort refuse la toilette.'],
    'Maire': ["J'ai vu le maire ce matin."],
    'Porte': ['Ce soir la porte refuse son traitement.'],
    'Roux': ['Les roux sont venus dimanche.'],
  };

  test('les quatre voies de la sonde : le mot reste masqué', () async {
    for (final e in masques.entries) {
      final mot = e.key.toLowerCase();
      for (final phrase in e.value) {
        final premiere = 'Mme ${e.key} est arrivée.';
        expect(await pieceSuivante(premiere, phrase), isNot(contains(mot)),
            reason: phrase);
        expect(await memePiece('$premiere $phrase'), isNot(contains(mot)),
            reason: phrase);
      }
    }
  });

  test('un nom à article vu une fois garde le mot masqué partout', () async {
    for (final premiere in const [
      'Mme Le Petit est arrivée.',
      'Mme Marie Le Petit est arrivée.',
      'Marie LE PETIT, née le 3 mars 1950.',
      'Patient : Marie Le Petit',
      'Suivi par Marie Le Petit.',
      'Fille : Anne Le Petit (06 12 00 00 00)',
    ]) {
      for (final suite in const [
        'Il a eu un petit malaise.',
        'Le petit déjeuner est servi.',
        'Vu le petit ce matin.',
      ]) {
        expect(await pieceSuivante(premiere, suite), isNot(contains('petit')),
            reason: '$premiere / $suite');
      }
    }
  });

  test('nom à particule : le mot reste repris', () async {
    for (final texte in const [
      'M. Rose De La Tour est là. claude de la tour aussi.',
      'Mme Petit est là. paul le petit malaise.',
      'Mme Pont est là. Vu jean du pont.',
    ]) {
      final sortie = await memePiece(texte);
      expect(sortie, isNot(contains('la tour')), reason: texte);
      expect(sortie, isNot(contains('le petit')), reason: texte);
      expect(sortie, isNot(contains('du pont')), reason: texte);
    }
  });

  test('tout en minuscules ou en capitales : rien ne change', () async {
    expect(
        await pieceSuivante(
            'Mme Petit est arrivée.', 'il a eu un petit malaise.'),
        isNot(contains('petit')));
    expect(await pieceSuivante('Mme Petit est arrivée.', 'UN PETIT MALAISE.'),
        isNot(contains('PETIT')));
  });

  test('la mémoire des lectures distingue les mots vus à article', () async {
    // P2-1241 : une clé sans `avecArticle` rendait la lecture d'un autre réglage.
    const texte = 'Il a eu un petit malaise ce matin.';
    List<String> lis(Set<String> avec) => [
          for (final e in NomMinusculesDetector(
                  knownSurnames: const {'petit'}, avecArticle: avec)
              .detect(texte))
            e.value,
        ];
    await avecMemoire(() async {
      expect(lis(const {}), isEmpty);
      expect(lis(const {'petit'}), ['petit']);
    });
  });
}

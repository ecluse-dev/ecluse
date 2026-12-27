import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/mot_courant.dart';
import 'package:ecluse_redact/src/heuristics/prenoms_autres_langues.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:test/test.dart';

/// P2-1513 (décision 359) : prénoms d'autres langues, sous le seuil de l'Insee.
/// Patronymes inventés.
void main() {
  const mentions = [
    'Thanh Quorvaux',
    'Thinh Zelgof',
    'Xiuying Brissolet',
    'Funmilayo Quorvaux',
    'BRISSOLET Andrzej',
  ];

  test('un prénom de la liste suivi d\'un nom est masqué en entier', () async {
    for (final mention in mentions.skip(1)) {
      final r = await Ecluse.redact('Le compte rendu de $mention est prêt.');
      for (final mot in mention.split(' ')) {
        expect(r.maskedText, isNot(contains(mot)), reason: mention);
      }
    }
  });

  test('un prénom de la liste seul au milieu d\'une phrase est masqué',
      () async {
    for (final prenom in ['Thinh', 'Xiuying', 'Funmilayo']) {
      final r = await Ecluse.redact('Nous avons vu $prenom ce matin.');
      expect(r.maskedText, isNot(contains(prenom)), reason: prenom);
    }
  });

  test('désactiver les prénoms de l\'Insee désactive aussi la liste', () async {
    const texte = 'Nous avons vu Funmilayo ce matin.';
    final r = await Ecluse.redact(texte, prenomsInsee: PrenomsInsee.desactive);
    expect(r.maskedText, texte);
  });

  test('les mots français de même graphie restent lisibles', () async {
    for (final texte in [
      'Vu Quorvaux ce matin.',
      'Le Lien Social se réunit mardi.',
      'Atelier Qi Gong à 14 h.',
      'Tournoi de Ping Pong jeudi.',
    ]) {
      final avec = await Ecluse.redact(texte);
      final sans =
          await Ecluse.redact(texte, prenomsInsee: PrenomsInsee.desactive);
      expect(avec.maskedText, sans.maskedText);
    }
  });

  test('la liste : formes normalisées, sous le seuil, sans mot outil', () {
    final insee = FirstNameFrequencies.integre();
    for (final p in prenomsAutresLangues) {
      expect(p, normName(p));
      expect(insee.effectif(p), lessThan(FirstNameFrequencies.seuilIntegre),
          reason: p);
    }
    // « Lê » plié vaut l'article, « Tú » le pronom, « Vũ » le participe.
    for (final outil in ['LE', 'TU', 'AN', 'SON', 'MA', 'VU', 'SANG', 'QI']) {
      expect(prenomsAutresLangues, isNot(contains(outil)));
    }
  });
}

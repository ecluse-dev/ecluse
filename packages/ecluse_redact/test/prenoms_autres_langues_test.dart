import 'package:ecluse_redact/ecluse_redact.dart';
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

  // P2-1557 : la liste ajoute, elle ne retire rien. Ces écritures étaient
  // masquées avant elle et repartaient en clair quand elle changeait la
  // définition d'un prénom pour les autres règles (grille du pilote, sonde de
  // #2179).
  test('un mot de la liste reste masqué en patronyme et après une élision',
      () async {
    for (final (texte, mots) in [
      ('LE SAC D’Chidi QUILMAR', ['Chidi', 'QUILMAR']),
      ('Karim (YANG)', ['Karim', 'YANG']),
      ('ide Julie (KOFI)', ['Julie', 'KOFI']),
      ('Solène M. Chiamaka', ['Solène', 'Chiamaka']),
      ('Solène M. de Chidi', ['Solène', 'Chidi']),
    ]) {
      final r = await Ecluse.redact(texte);
      for (final mot in mots) {
        expect(r.maskedText, isNot(contains(mot)), reason: texte);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    }
  });

  test('un dossier apprend toujours le patronyme qui est dans la liste',
      () async {
    for (final premier in [
      'Karim (YANG) est entré.',
      'Mail de solene.yang@exemple.fr',
    ]) {
      final dossier = Dossier();
      await Ecluse.redact(premier, dossier: dossier);
      final r = await Ecluse.redact('Yang refuse le repas.', dossier: dossier);
      expect(r.maskedText, isNot(contains('Yang')), reason: premier);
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

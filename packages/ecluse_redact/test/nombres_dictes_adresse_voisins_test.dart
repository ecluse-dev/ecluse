import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-783, reprise après le verdict « bloquant » de la sonde : une adresse
/// dictée ne doit jamais faire perdre le masquage d'une donnée voisine que
/// la base masque déjà (téléphone, e-mail, FINESS, SIRET, nom). Chemin
/// mesuré : `Ecluse.redact`. Textes synthétiques.
void main() {
  const adresses = [
    'douze rue des lilas soixante-dix mille vesoul',
    'cent treize impasse du moulin deux cinq zéro zéro zéro besançon',
    'quarante-deux avenue jean jaurès trente-neuf mille cent dole',
  ];

  // texte après l'adresse, fragments qui ne doivent pas rester en clair
  const apres = <(String, List<String>)>[
    (
      'téléphone zéro six trente-neuf quatre-vingt-dix-huit douze trente-quatre',
      ['trente-neuf', 'quatre-vingt-dix-huit', 'trente-quatre']
    ),
    (
      'portable zéro trois cinquante-trois zéro un douze trente-quatre',
      ['cinquante-trois', 'douze trente-quatre']
    ),
    ('nadia.benali@example.org', ['benali', 'example']),
    ('mail paul.martin@example.org', ['martin', 'example']),
    ('contact@example.org', ['contact', 'example']),
    (
      'finess deux cinq zéro zéro neuf huit sept six un',
      ['neuf huit sept six un']
    ),
    (
      'siret neuf un deux trois quatre cinq six sept cinq zéro zéro zéro un sept',
      ['un deux trois quatre cinq six sept']
    ),
    ('ancienne adresse paul martin', ['martin']),
  ];

  for (final adresse in adresses) {
    for (final (suite, fragments) in apres) {
      final texte = 'habite $adresse $suite';
      test('après l\'adresse : $suite', () async {
        final r = await Ecluse.redact(texte);
        for (final f in fragments) {
          expect(r.maskedText, isNot(contains(f)), reason: texte);
        }
        expect(r.maskedText, isNot(contains('lilas')));
        expect(r.maskedText, isNot(contains('moulin')));
        expect(r.maskedText, isNot(contains('jaurès')));
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  }

  // un prénom ou un nom juste avant le numéro dicté
  for (final avant in ['paul', 'martin', 'nadia', 'sophie']) {
    for (final numero in [
      'deux',
      'douze',
      'quatre',
      'cent sept',
      'vingt et un'
    ]) {
      final texte = '$avant $numero rue des lilas soixante-dix mille vesoul';
      test('avant l\'adresse : $texte', () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains(avant)), reason: texte);
        expect(r.maskedText, isNot(contains('lilas')), reason: texte);
        expect(r.maskedText, isNot(contains('vesoul')), reason: texte);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  }

  // Un établissement en minuscules collé avant l'adresse : l'entité lue sur le
  // texte d'origine s'étend sur les mots-nombres du téléphone dicté qui suit
  // et, plus longue, écartait le téléphone (contrôle de fin de tâche de P2-783,
  // comparaison avec `main` : « un douze trente-quatre » restait en clair).
  for (final adresse in adresses) {
    for (final (suite, fragments) in apres.take(2)) {
      final texte = 'ehpad les tilleuls $adresse $suite';
      test('établissement avant, téléphone après : $texte', () async {
        final r = await Ecluse.redact(texte);
        for (final f in fragments) {
          expect(r.maskedText, isNot(contains(f)), reason: texte);
        }
        expect(r.maskedText, isNot(contains('tilleuls')), reason: texte);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  }
}

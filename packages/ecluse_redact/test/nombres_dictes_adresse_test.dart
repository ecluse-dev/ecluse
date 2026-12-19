import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-783 : adresse dictée en toutes lettres (numéro, voie, code postal,
/// commune) masquée comme l'adresse en chiffres. Mesure P2-768 : 88 % des
/// caractères d'adresse en clair avant ; texte « dicté » en minuscules, sans
/// ponctuation. Tous les textes sont synthétiques.
void main() {
  Future<List<DetectedEntity>> adresses(String t) async =>
      (await Ecluse.redact(t))
          .entities
          .where((e) => e.type == EntityType.adresse)
          .toList();

  group('adresses dictées : couvertes en entier', () {
    const cas = <(String, String, String)>[
      // texte, début de l'adresse, fin de l'adresse (commune comprise)
      (
        'adresse du patient cent treize impasse du moulin deux cinq zéro zéro zéro besançon merci',
        'cent treize',
        'besançon'
      ),
      (
        'courrier à envoyer au cent sept place de la mairie vingt-cinq mille besançon merci',
        'cent sept',
        'besançon'
      ),
      (
        'elle habite au soixante et onze avenue jean jaurès trois neuf un zéro zéro dole merci',
        'soixante et onze',
        'dole'
      ),
      (
        'elle habite au douze rue des lilas soixante-dix mille vesoul merci',
        'douze',
        'vesoul'
      ),
      (
        'adresse du patient vingt-six rue victor hugo vingt-cinq mille trois cents pontarlier merci',
        'vingt-six',
        'pontarlier'
      ),
      (
        'courrier à envoyer au quatre-vingt-dix chemin du bois trente-neuf mille cent dole merci',
        'quatre-vingt-dix',
        'dole'
      ),
    ];
    for (final (texte, debut, fin) in cas) {
      test(texte, () async {
        final a = await adresses(texte);
        expect(a, hasLength(1), reason: texte);
        expect(a.single.start, texte.indexOf(debut));
        expect(a.single.end,
            greaterThanOrEqualTo(texte.indexOf(fin) + fin.length));
        expect(a.single.value, texte.substring(a.single.start, a.single.end));
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains(fin)));
        expect(r.maskedText, isNot(contains(debut)));
      });
    }
  });

  test('un nom voisin est masqué lui aussi, jamais à moitié', () async {
    for (final t in [
      'monsieur paul martin quatre rue du stade quatre-vingt-dix mille belfort tel',
      'madame dupont habite au douze rue des lilas soixante-dix mille vesoul',
      'adresse de nadia benali quarante deux rue des écoles vingt-cinq mille trois cents pontarlier',
    ]) {
      final m = (await Ecluse.redact(t)).maskedText;
      expect(m, isNot(contains('martin')), reason: t);
      expect(m, isNot(contains('dupont')), reason: t);
      expect(m, isNot(contains('benali')), reason: t);
      expect(m, isNot(contains('rue')), reason: t);
    }
  });

  test('le texte reçu n\'est pas réécrit : la valeur est la tranche d\'origine',
      () async {
    const t =
        'adresse du patient cent treize impasse du moulin deux cinq zéro zéro zéro besançon merci';
    final r = await Ecluse.redact(t);
    for (final e in r.entities) {
      expect(t.substring(e.start, e.end), e.value);
    }
  });

  group('rejets : rien de masqué comme adresse', () {
    for (final t in [
      'il a vu une rue calme puis a payé vingt-cinq mille euros',
      'nous avons trois places de parking à deux cent mille euros',
      'la rue du onze novembre est fermée',
      // sans code postal dicté : hors périmètre de P2-783
      'douze rue des lilas soixante-dix mille',
      'cent treize impasse du moulin',
      // pas de numéro dicté
      'impasse du moulin deux cinq zéro zéro zéro besançon',
      // code postal impossible (plus de 95 milliers)
      'douze rue des lilas quatre-vingt-dix-neuf mille vesoul',
    ]) {
      test(t, () async {
        expect(await adresses(t), isEmpty, reason: t);
      });
    }
  });

  test('un texte sans mot de voie est inchangé (aucune adresse)', () async {
    expect(await adresses('je suis arrivé à vingt-cinq mille tours'), isEmpty);
  });

  test('cent adresses dictées dans un même texte : toutes masquées', () async {
    const unite = 'courrier au douze rue des lilas vingt-cinq mille besançon. ';
    final t = unite * 100;
    final a = await adresses(t);
    expect(a, hasLength(100));
    expect(a.last.end, greaterThanOrEqualTo(t.lastIndexOf('besançon') + 8));
  });
}

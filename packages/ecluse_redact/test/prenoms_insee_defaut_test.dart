import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:test/test.dart';

/// P2-615 (décisions 132 et 133) : `prenomsInsee` est actif par défaut, avec la
/// table compilée dans le code (aucun asset, aucun chargement par l'appelant).
///
/// Les prénoms ci-dessous sont absents de `frenchFirstNames` (liste écrite à
/// la main) et présents au fichier de l'INSEE ; les patronymes sont inventés.
void main() {
  const phrase = 'Contacter Souleymane Aubry demain.';

  test('sans argument : « Prénom INSEE + Nom » est masqué', () async {
    final r = await Ecluse.redact(phrase);
    expect(r.maskedText.contains('Souleymane'), isFalse);
    expect(r.maskedText.contains('Aubry'), isFalse);
    expect(Ecluse.restore(r.maskedText, r.mapping), phrase);
  });

  test('désactivation explicite : la sortie est celle d\'avant (en clair)',
      () async {
    final r = await Ecluse.redact(phrase, prenomsInsee: PrenomsInsee.desactive);
    expect(r.maskedText, phrase);
  });

  test('PrenomsInsee.desactive : pas d\'effectifs, jamais de détecteur', () {
    expect(PrenomsInsee.desactive.actif, isFalse);
    expect(() => PrenomsInsee.desactive.effectifs, throwsStateError);
    expect(() => PrenomInseeDetector(PrenomsInsee.desactive), throwsStateError);
  });

  test('detect et Apercu.propose suivent le même défaut que redact', () async {
    expect(await Ecluse.detect(phrase), isNotEmpty);
    expect(await Ecluse.detect(phrase, prenomsInsee: PrenomsInsee.desactive),
        isEmpty);
    final p = await Apercu.propose(phrase);
    expect(p.entites.any((e) => e.valeur == 'Souleymane Aubry'), isTrue);
    final q =
        await Apercu.propose(phrase, prenomsInsee: PrenomsInsee.desactive);
    expect(q.entites, isEmpty);
  });

  test('même résultat qu\'avec les effectifs chargés à la main (seuil 20)',
      () async {
    final f = FirstNameFrequencies(
        fileAssets(assetsDir: '../ecluse_reference/assets'));
    await f.load();
    final textes = [
      phrase,
      'Contacter Oleksandr Guimard demain. France Travail a répondu.',
      'Yaroslav Petit et Paris Cedex, ange gardien, Patient Stable.',
      'Ginette Moreau (Marcelle Dubois) puis Andrée Martin.',
    ];
    for (final t in textes) {
      final a = await Ecluse.redact(t);
      final b = await Ecluse.redact(t, prenomsInsee: PrenomsInsee(f));
      expect(a.maskedText, b.maskedText);
    }
  });

  test('les paires exclues (P2-150) restent en clair par défaut', () async {
    for (final t in [
      'Voir France Travail pour cela.',
      'Le Patient Stable est rentré.',
      'Adresse : Paris Cedex.',
    ]) {
      expect((await Ecluse.redact(t)).maskedText, t, reason: t);
    }
  });

  test('détecteurs fournis par l\'appelant : jamais complétés à son insu',
      () async {
    final seul = await Ecluse.redact(phrase, detectors: const []);
    expect(seul.maskedText, phrase);
    final explicite = await Ecluse.redact(phrase,
        detectors: const [], prenomsInsee: PrenomsInsee.integre());
    expect(explicite.maskedText.contains('Aubry'), isFalse);
  });

  test(
      'PrenomsInsee.integre : seuil au-dessous de 20 refusé, seuil plus haut '
      'accepté', () {
    expect(() => PrenomsInsee.integre(seuil: 19), throwsArgumentError);
    expect(PrenomsInsee.integre(seuil: 20).seuil, 20);
    expect(PrenomsInsee.integre(seuil: 5000).seuil, 5000);
  });

  test('aucune valeur du texte dans le message d\'exception', () {
    try {
      PrenomsInsee.integre(seuil: 3);
      fail('doit lever');
    } on ArgumentError catch (e) {
      expect(e.toString().contains('Souleymane'), isFalse);
    }
  });

  test('les entités sont de type nom, confiance 0,6, positions exactes',
      () async {
    final e = (await Ecluse.detect(phrase)).single;
    expect(e.type, EntityType.nom);
    expect(e.confidence, 0.6);
    expect(phrase.substring(e.start, e.end), 'Souleymane Aubry');
  });

  test(
      '« Patient » (mot d\'étiquette et prénom INSEE) : seul le nom est masqué',
      () async {
    final r = await Ecluse.redact('Patient Morvan sorti.');
    expect(r.maskedText, startsWith('Patient '));
    expect(r.maskedText, isNot(contains('Morvan')));
    expect(Ecluse.restore(r.maskedText, r.mapping), 'Patient Morvan sorti.');
  });
}

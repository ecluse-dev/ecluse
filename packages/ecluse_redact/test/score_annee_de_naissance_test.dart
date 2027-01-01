import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:ecluse_reid/ecluse_reid.dart';
import 'package:test/test.dart';

/// P2-1514 : « né en 1944 » compte comme un âge avec une date de référence.
/// Phrases inventées.
void main() {
  late EcluseReference ref;
  setUpAll(() async {
    ref = EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
    await ref.preload();
  });

  const date = (2026, 12, 27);
  Future<RedactResult> lire(String t, {ReferenceDate? le = date}) =>
      Ecluse.redact(t, riskReference: ref, dateDeReference: le);
  Iterable<String> ages(RedactResult r) => r.risque!.evaluation.qis
      .where((q) => q.type == QiType.age)
      .map((q) => q.value);

  test('l\'année seule donne les deux âges possibles', () async {
    for (final (texte, tranche) in [
      ('Un homme né en 1944 vit à Arbois.', '81-82'),
      ('Une femme née en 1944 vit à Arbois.', '81-82'),
      ('Le patient, né en 1950, habite à Dole.', '75-76'),
      ('Il est né en 1944. Il vit à Arbois.', '81-82'),
      ('Née en 1944.\nVit à Arbois.', '81-82'),
      ('Mme Sophie Verdier, née en 1944, habite à Dole.', '81-82'),
    ]) {
      final r = await lire(texte);
      expect(ages(r), [tranche], reason: texte);
      expect(r.risque!.evaluation.statut, EvaluationStatut.evalue,
          reason: texte);
      expect(r.risque!.evaluation.indicesNonComptes, isEmpty, reason: texte);
      expect(r.maskedText, (await lire(texte, le: null)).maskedText,
          reason: texte);
    }
  });

  test('avec la date d\'un dossier aussi', () async {
    final r = await Ecluse.redact('Un homme né en 1944 vit à Arbois.',
        riskReference: ref, dossier: Dossier(dateDeReference: date));
    expect(ages(r), ['81-82']);
  });

  test('les deux âges à cheval sur une décennie se généralisent', () async {
    final r = await lire('Un homme né en 1946 vit à Arbois.');
    expect(ages(r), ['79-80']);
    for (final s in r.risque!.suggestions) {
      expect(s.candidat.to, isNotNull);
    }
    expect(
        r.risque!.evaluation.qis.singleWhere((q) => q.type == QiType.age).level,
        2);
  });

  test('sans date, l\'année seule est « non évaluable » avec son motif',
      () async {
    final r = await lire('Un homme né en 1944 attend un appel.', le: null);
    expect(r.risque!.evaluation.statut, EvaluationStatut.nonEvaluable);
    expect(r.risque!.evaluation.motifs.join(), contains('date de référence'));
    expect(r.risque!.evaluation.motifs.join(), isNot(contains('1944')));
  });

  test('sans date, avec un lieu : au mieux moyen, et la note le dit', () async {
    final ev = (await lire('Un homme né en 1944 vit à Arbois.', le: null))
        .risque!
        .evaluation;
    expect(ev.estimate!.band, isNot(RiskBand.faible));
    expect(ev.notes.last, contains('date de référence'));
  });

  test('un âge écrit l\'emporte sur l\'année', () async {
    final r = await lire('Un homme de 82 ans, né en 1944, vit à Arbois.');
    expect(ages(r), ['82']);
  });

  test('200 années qui ne sont pas la naissance de la personne', () async {
    const gabarits = [
      'L\'association née en {a} siège à Arbois.',
      'Le projet, né en {a}, continue à Dole.',
      'La chorale d\'Arbois est ancienne. Elle est née en {a}.',
      'Né en {a}, le festival de Dole revient.',
      'Ce service est né en {a} à Poligny.',
      'L\'idée est née en {a} à Dole.',
      'La résidence des Tilleuls, née en {a}, accueille à Gray.',
      'Le mouvement né en {a} se réunit à Vesoul.',
      'Son fils né en {a} vit à Dole.',
      'Le fils de Mme Verdier, né en {a}, vit à Gray.',
    ];
    var comptees = 0;
    var total = 0;
    for (final g in gabarits) {
      for (var i = 0; i < 20; i++) {
        total++;
        final texte = g.replaceAll('{a}', '${1940 + 4 * i}');
        if (ages(await lire(texte)).isNotEmpty) comptees++;
      }
    }
    expect(total, 200);
    expect(comptees, 0);
  });

  test('« il est né » devant une apposition, « un garçon » : non comptés',
      () async {
    for (final texte in [
      'Il est né en 2012, ce protocole de Dole, à revoir.',
      'Elle est née en 2008, la commission de Gray, et se réunit.',
      'La fratrie de Dole compte un garçon né en 2001.',
    ]) {
      expect(ages(await lire(texte)), isEmpty, reason: texte);
    }
  });

  test('une date de référence antérieure à l\'année ne donne pas d\'âge',
      () async {
    final r = await lire('Un homme né en 2030 vit à Arbois.');
    expect(ages(r), isEmpty);
  });
}

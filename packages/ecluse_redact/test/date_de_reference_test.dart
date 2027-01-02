import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Date de référence passée à `Ecluse.redact` et au `Dossier` (P2-475,
/// décision 91). Elle active la règle « date + âge » de P2-474 ; le cœur ne lit
/// jamais l'horloge. Données synthétiques.
void main() {
  const reference = (2026, 12, 9);
  // « : » et « veuve » séparent la date du nom et de l'âge : sans l'option, la règle P2-1802 (date
  // collée à un âge, toujours active) ne la lit pas.
  const texte = 'Mme Quenelle : 14/03/1958, veuve, 68 ans, vit seule.';
  const date = '14/03/1958';

  test('sans paramètre : la date reste en clair (comportement inchangé)',
      () async {
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, contains(date));
    expect(await Ecluse.detect(texte), hasLength(1));
  });

  test('redact : la date est masquée et restaurée à l\'identique', () async {
    final r = await Ecluse.redact(texte, dateDeReference: reference);
    expect(r.maskedText,
        '[NOM_1] : [DATE_NAISSANCE_1], veuve, 68 ans, vit seule.');
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });

  test('detect rend exactement les entités de redact', () async {
    final d = await Ecluse.detect(texte, dateDeReference: reference);
    final r = await Ecluse.redact(texte, dateDeReference: reference);
    expect([for (final e in d) (e.type, e.start, e.end)],
        [for (final e in r.entities) (e.type, e.start, e.end)]);
  });

  test('la date passée est celle utilisée, pas une autre', () async {
    // À cette date la personne a 38 ans : « 68 ans » n'est pas cohérent.
    final r = await Ecluse.redact(texte, dateDeReference: (1996, 12, 9));
    expect(r.maskedText, contains(date));
  });

  group('dossier', () {
    test('sa date vaut pour chaque pièce, sans la repasser', () async {
      final d = Dossier(dateDeReference: reference);
      addTearDown(d.fermer);
      final un = await Ecluse.redact(texte, dossier: d);
      final deux = await Ecluse.redact(
          'Rappel : M. Zorglub, 02/05/1960, 66 ans.',
          dossier: d);
      expect(un.maskedText, isNot(contains(date)));
      expect(deux.maskedText, contains('[DATE_NAISSANCE_2]'));
      expect(d.restore(un.maskedText), texte);
      expect(
          await Ecluse.detect(texte, dossier: d), hasLength(2)); // patronymes
    });

    test('la date de l\'appel l\'emporte sur celle du dossier', () async {
      final d = Dossier(dateDeReference: (1996, 12, 9));
      addTearDown(d.fermer);
      expect(
          (await Ecluse.redact(texte, dossier: d)).maskedText, contains(date));
      expect(
          (await Ecluse.redact(texte, dossier: d, dateDeReference: reference))
              .maskedText,
          isNot(contains(date)));
    });

    test('un dossier sans date laisse le comportement inchangé', () async {
      final d = Dossier();
      addTearDown(d.fermer);
      expect(
          (await Ecluse.redact(texte, dossier: d)).maskedText, contains(date));
    });

    test('l\'aperçu propose ce que redact masquerait', () async {
      final d = Dossier(dateDeReference: reference);
      addTearDown(d.fermer);
      final p = await Apercu.propose(texte, dossier: d);
      expect([for (final e in p.entites) e.valeur], contains(date));
      final r = await Apercu.applique(p, const DecisionApercu(),
          texteAEnvoyer: texte, dossier: d);
      expect(r.maskedText, isNot(contains(date)));
      expect(d.restore(r.maskedText), texte);
    });

    test('toString ne montre pas la date', () {
      final d = Dossier(dateDeReference: reference);
      expect(d.toString(), 'Dossier(ouvert)');
      d.fermer();
      expect(d.toString(), 'Dossier(fermé)');
    });
  });

  test('avec les formes verbales (liste de détecteurs reconstruite)', () async {
    final r = await Ecluse.redact(texte,
        dateDeReference: reference, formesVerbales: const {'félicite'});
    expect(r.maskedText, isNot(contains(date)));
  });

  test('des détecteurs fournis par l\'appelant ne sont jamais modifiés',
      () async {
    final r = await Ecluse.redact(texte,
        detectors: Ecluse.defaultDetectors, dateDeReference: reference);
    expect(r.maskedText, contains(date));
  });

  test('une date inexistante est refusée, sans la citer', () {
    for (final mauvaise in [(2026, 13, 1), (2026, 2, 30), (0, 1, 1)]) {
      for (final appel in <void Function()>[
        () => Ecluse.redact(texte, dateDeReference: mauvaise),
        () => Ecluse.detect(texte, dateDeReference: mauvaise),
        () => Dossier(dateDeReference: mauvaise),
      ]) {
        expect(
            appel,
            throwsA(isA<ArgumentError>().having((e) => e.toString(), 'message',
                isNot(contains('${mauvaise.$2}, ')))));
      }
    }
  });

  test('le cœur n\'appelle jamais l\'horloge (règle 6)', () {
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      expect(f.readAsStringSync(), isNot(contains('DateTime.now')),
          reason: f.path);
    }
  });
}

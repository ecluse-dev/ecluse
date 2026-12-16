import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-652 (option A de `agent/specs/P2-649.md`) : numérotation décalée par
/// dossier. Désactivée par défaut ; avec `Random` injecté, les jetons d'un
/// dossier partent d'un décalage tiré dans [1000, 9000].
const _texte = 'Mme Sophie Verdier, tél 01 99 00 12 34, mail '
    's.verdier@example.fr. Mme Verdier rappelle.';

int _numero(String jeton) =>
    int.parse(RegExp(r'_(\d+)').firstMatch(jeton)!.group(1)!);

void main() {
  test('désactivée par défaut : [NOM_1] comme avant', () async {
    final d = Dossier();
    final r = await Ecluse.redact(_texte, dossier: d);
    expect(r.maskedText, contains('[NOM_1]'));
  });

  test('avec option : numéros dans [1001, 9999], reproductibles par graine',
      () async {
    final a = await Ecluse.redact(_texte,
        dossier: Dossier(numerotationDecalee: Random(7)));
    final b = await Ecluse.redact(_texte,
        dossier: Dossier(numerotationDecalee: Random(7)));
    expect(a.maskedText, b.maskedText);
    expect(a.maskedText, isNot(contains('_1]')));
    for (final j in a.mapping.jetons) {
      expect(_numero(j), inInclusiveRange(1001, 9999), reason: j);
    }
    // Les numéros d'un dossier se suivent, par type.
    final c = await Ecluse.redact('Mme Sophie Verdier et M. Jean Dupont.',
        dossier: Dossier(numerotationDecalee: Random(3)));
    final noms = [for (final j in c.mapping.jetons) _numero(j)]..sort();
    expect(noms[1], noms[0] + 1);
  });

  test('aller-retour exact dans le dossier, variantes comprises', () async {
    final d = Dossier(numerotationDecalee: Random(11));
    const t = 'M. Jean Dupont rencontre M. Dupont puis Mme Marie Dupont.';
    final r = await Ecluse.redact(t, dossier: d);
    expect(d.restore(r.maskedText), t);
    final (texte, signaux) = Ecluse.restoreAvecRapport(r.maskedText, r.mapping);
    expect(texte, t);
    expect(signaux, isEmpty);
  });

  test('jeton d\'un autre dossier : laissé et signalé, jamais restauré',
      () async {
    final d1 = Dossier(numerotationDecalee: Random(1));
    final d2 = Dossier(numerotationDecalee: Random(2));
    final r1 = await Ecluse.redact('Mme Sophie Verdier.', dossier: d1);
    final r2 = await Ecluse.redact('M. Jean Dupont.', dossier: d2);
    final etranger = r2.mapping.jetons.single;
    expect(r1.mapping.jetons, isNot(contains(etranger)));
    final (texte, signaux) =
        Ecluse.restoreAvecRapport('Bonjour $etranger', r1.mapping);
    expect(texte, 'Bonjour $etranger');
    expect(signaux, hasLength(1));
    expect(texte, isNot(contains('Verdier')));
  });

  test('sans l\'option, le même scénario restaure à tort (défaut mesuré)',
      () async {
    final r1 = await Ecluse.redact('Mme Sophie Verdier.', dossier: Dossier());
    final r2 = await Ecluse.redact('M. Jean Dupont.', dossier: Dossier());
    final (texte, signaux) = Ecluse.restoreAvecRapport(
        'Bonjour ${r2.mapping.jetons.single}', r1.mapping);
    expect(texte, contains('Verdier'));
    expect(signaux, isEmpty);
  });

  test('littéral du texte : numéroté à partir du décalage', () async {
    final d = Dossier(numerotationDecalee: Random(5));
    final r = await Ecluse.redact('Gabarit [NOM_1] seul.', dossier: d);
    expect(r.maskedText, isNot(contains('[LITTERAL_1]')));
    expect(d.restore(r.maskedText), 'Gabarit [NOM_1] seul.');
  });

  test('marge épuisée : refus explicite, état du dossier inchangé', () async {
    final d = Dossier(numerotationDecalee: Random(9));
    await Ecluse.redact('M. Jean Dupont.', dossier: d);
    final noms = [
      for (var i = 0; i < 1000; i++)
        'Mme Prenom${_lettres(i)} Famille${_lettres(i)}'
    ].join(', ');
    await expectLater(Ecluse.redact(noms, dossier: d),
        throwsA(isA<NumerotationEpuiseeException>()));
    final apres = await Ecluse.redact('M. Jean Dupont.', dossier: d);
    expect(apres.mapping.jetons, hasLength(1));
  });

  test('l\'exception ne contient aucune valeur', () {
    const e = NumerotationEpuiseeException();
    expect(e.toString(), isNot(contains('Dupont')));
    expect(e.toString(), contains('Numerotation'));
  });
}

String _lettres(int n) {
  const a = 'abcdefghij';
  return n.toString().split('').map((c) => a[int.parse(c)]).join();
}

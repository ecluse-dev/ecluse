// P2-1831 : un jeton de nom ne franchit pas une tabulation. Données inventées.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  for (final texte in [
    'Nom\tPrénom\tChambre\nRomi\tEmma\t12\nSoltan\tClaire\t3',
    'Prénom\tNom\tChambre\nEmma\tRomi\t12\nClaire\tSoltan\t3',
    'Emma\tRomi\nClaire\tSoltan',
    'Romi  \t  Emma',
  ]) {
    test('aucun jeton à cheval : ${texte.replaceAll('\t', '→')}', () async {
      final r = await Ecluse.redact(texte);
      for (final e in r.entities) {
        expect(e.value, isNot(contains('\t')));
      }
      expect(
          '\t'.allMatches(r.maskedText).length, '\t'.allMatches(texte).length);
      for (final n in ['Romi', 'Emma', 'Soltan', 'Claire']) {
        expect(r.maskedText, isNot(contains(n)));
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      final lu = await Ecluse.detect(texte);
      expect([for (final e in lu) (e.start, e.end)],
          [for (final e in r.entities) (e.start, e.end)]);
    });
  }

  test('le dossier apprend toujours le patronyme de la paire', () async {
    final d = Dossier();
    await Ecluse.redact('Emma\tRomi', dossier: d);
    final r = await Ecluse.redact('Romi dort.', dossier: d);
    expect(r.maskedText, isNot(contains('Romi')));
  });

  // Le patch simple démasquait 79 dossiers sur 25 000 : la reprise à particule
  // se lisait sur la table, qui n'a plus que les cellules.
  for (final piece in ['Emma\tDe La Tour', 'Emma De La\tTour']) {
    test(
        'dossier : « De La Tour » reste repris après '
        '${piece.replaceAll('\t', '→')}', () async {
      final d = Dossier();
      addTearDown(d.fermer);
      await Ecluse.redact(piece, dossier: d);
      final r = await Ecluse.redact('Revoir De La Tour demain.', dossier: d);
      expect(r.maskedText, isNot(contains('Tour')));
    });
  }

  test('aperçu : mêmes bornes que l\'envoi, patronyme appris', () async {
    const texte = 'Nom\tPrénom\tChambre\nRomi\tEmma\t12';
    final d = Dossier();
    addTearDown(d.fermer);
    final p = await Apercu.propose(texte, dossier: d);
    final lu = await Ecluse.detect(texte);
    expect([for (final e in p.entites) (e.start, e.end)],
        [for (final e in lu) (e.start, e.end)]);
    final r = await Apercu.applique(p, const DecisionApercu(),
        texteAEnvoyer: texte, dossier: d);
    expect('\t'.allMatches(r.maskedText).length, 4);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    final suite = await Ecluse.redact('Romi dort.', dossier: d);
    expect(suite.maskedText, isNot(contains('Romi')));
  });

  test('aperçu : une cellule refusée laisse l\'autre masquée', () async {
    const texte = 'Emma\tRomi';
    final p = await Apercu.propose(texte);
    final r = await Apercu.applique(p, const DecisionApercu(refusees: {0}),
        texteAEnvoyer: texte);
    expect(r.maskedText, startsWith('Emma\t'));
    expect(r.maskedText, isNot(contains('Romi')));
  });
}

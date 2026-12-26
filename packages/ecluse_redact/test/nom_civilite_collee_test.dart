import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1146 : « Vu Mr quorvaux », « Vu M.quorvaux », « Mme «quorvaux» » en
/// minuscules partaient en clair. Noms inventés, fabriqués par syllabes.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  const debuts = ['quor', 'brel', 'drou', 'zav', 'kel', 'mor', 'trib', 'vast'];
  const milieux = ['va', 'mi', 'lo', 'ri', 'du'];
  const fins = ['vaux', 'nec', 'gard', 'lin', 'rec'];
  // 200 noms : 8 × 5 × 5.
  final noms = [
    for (final d in debuts)
      for (final m in milieux)
        for (final f in fins) '$d$m$f',
  ];

  const formes = [
    'vu mr @ ce matin.',
    'Vu Mr. @ ce matin.',
    'mr le @ est là.',
    'Vu M.@ ce matin.',
    'vu mme.@ ce matin.',
    'vu dr.@ ce matin.',
    'Mme «@» est là.',
    'mme « @ » est là.',
    'mme "@" est là.',
    'vu monsieur “@” ce matin.',
  ];

  for (final forme in formes) {
    test('« $forme » : 5 % en clair au plus', () async {
      var enClair = 0;
      for (final nom in noms) {
        final t = forme.replaceAll('@', nom);
        final r = await Ecluse.redact(t);
        if (r.maskedText.contains(nom)) enClair++;
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
      }
      expect(enClair, lessThanOrEqualTo(noms.length ~/ 20));
    });
  }

  test('le nom établi est repris dans le texte et la pièce suivante', () async {
    for (final t in [
      'vu mr drouvanec. drouvanec dort.',
      'vu m.drouvanec. drouvanec dort.',
      'mme «drouvanec» est là. drouvanec dort.',
    ]) {
      final d = Dossier();
      expect((await Ecluse.redact(t, dossier: d)).maskedText,
          isNot(contains('drouvanec')),
          reason: t);
      expect(
          (await Ecluse.redact('drouvanec rappelle.', dossier: d)).maskedText,
          isNot(contains('drouvanec')),
          reason: t);
    }
  });

  test('prénom et nom entre guillemets sont masqués ensemble', () async {
    for (final t in [
      'mme «sophie quorvaux» est là.',
      'mme «quorvaux sophie» est là.',
    ]) {
      final r = await masque(t);
      expect(r, isNot(contains('quorvaux')), reason: t);
      expect(r, isNot(contains('sophie')), reason: t);
    }
  });

  test('sans nom, rien ne change', () async {
    for (final t in [
      'le 3m.quorvaux',
      '5m de long.',
      'à 5 m.environ',
      'Mr',
      'vu mr hier.',
      'mr et mme sont là.',
      'mme «la directrice» est là.',
      'monsieur "refuse" tout.',
      'voir m.pdf joint.',
      'page www.dr.quorvaux.example en ligne.',
      'mme "est" notée.',
    ]) {
      expect(await masque(t), t);
    }
  });
}

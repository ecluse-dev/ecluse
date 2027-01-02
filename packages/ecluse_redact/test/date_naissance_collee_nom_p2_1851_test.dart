import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1851 (décision 417, règle de `agent/specs/P2-1803.md`) : une date
/// collée à un nom déjà masqué, jusqu'à l'année 2010, est une naissance.
/// Données synthétiques.
void main() {
  const formes = [
    'Mme Zorvor ({d})',
    'Zorvor Julie {d}',
    'Julie Zorvor, du {d}.',
    'ZORVOR Paul - {d} - chambre 12',
    'Monsieur Zorvor du {d} est sorti.',
    'Mme Zorvor° {d}',
    'Mme Zorvor * {d}',
    'Patient : Zorvor Paul ({d})',
  ];

  String deux(int n) => '$n'.padLeft(2, '0');

  /// Date d'indice [i], écrite tour à tour dans quatre formats.
  String date(int i, int annee) {
    final j = deux(i % 28 + 1), m = deux(i % 12 + 1);
    return switch (i % 4) {
      0 => '$j/$m/${deux(annee % 100)}',
      1 => '$j/$m/$annee',
      2 => '$j.$m.$annee',
      _ => '$j-$m-$annee',
    };
  }

  for (final forme in formes) {
    test('masquée sur 50 : $forme', () async {
      final enClair = <String>[];
      for (var i = 0; i < 50; i++) {
        // Cinquante années de 1930 à 2010, borne comprise.
        final d = date(i, i == 49 ? 2010 : 1930 + (i * 80) ~/ 49);
        final texte = forme.replaceAll('{d}', d);
        final r = await Ecluse.redact(texte);
        if (r.maskedText.contains(d)) enClair.add(texte);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
      expect(enClair, isEmpty);
    });
  }

  test('année sur deux chiffres ambiguë : « 12/03/08 » masquée', () async {
    for (final d in ['12/03/08', '12/03/10', '12/03/24', '12/03/28']) {
      expect((await Ecluse.redact('Mme Zorvor ($d)')).maskedText,
          isNot(contains(d)));
    }
  });

  test('témoins de rendez-vous 2025 à 2027 : rien de masqué', () async {
    final masquees = <String>[];
    for (final forme in formes) {
      for (final d in [
        '12/03/2025',
        '12/03/2026',
        '12/03/2027',
        '12/03/25',
        '12/03/26',
        '12/03/27',
      ]) {
        final texte = forme.replaceAll('{d}', d);
        if (!(await Ecluse.redact(texte)).maskedText.contains(d)) {
          masquees.add(texte);
        }
      }
    }
    expect(masquees, isEmpty);
  });

  test('nom masqué derrière « M. et » ou « née »', () async {
    for (final texte in [
      'M. et Mme Zorvor (12/03/1948)',
      // Attendu « intacte » avant P2-1851 (date d'un couple) : masqué depuis.
      'M. et Mme Quenelle, 12/06/1976, 50 ans.',
      'Mmes Quenelle et Zorglub, 12/06/1976, 50 ans.',
      'Mme Zorvor, née Balzuc (12/03/1948)',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText,
          isNot(anyOf(contains('12/03/1948'), contains('12/06/1976'))),
          reason: texte);
    }
  });

  test('lieu ou diplôme pris pour un nom : date lisible', () async {
    for (final texte in [
      'École Jules Ferry, 19-12-1981',
      'Espace Bébés, 09/07/1997',
      'julie@exemple.fr – BTS Comptabilité – 12/03/2005 – Lycée de Valmorin',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText,
          isNot(contains('[DATE_NAISSANCE')),
          reason: texte);
    }
  });

  test('borne : 2011 reste lisible, comme une date sans nom collé', () async {
    for (final texte in [
      'Mme Zorvor (12/03/2011)',
      'Mme Zorvor, opérée le 12/03/2005.',
      'Mme Zorvor : 12/03/2005',
      'Mme Zorvor\n12/03/2005',
      'Réunion du 12/03/2005.',
      'Mme Zorvor (12/03-2005)',
    ]) {
      final d = RegExp(r'12/03.\d+').firstMatch(texte)![0]!;
      expect((await Ecluse.redact(texte)).maskedText, contains(d),
          reason: texte);
    }
  });
}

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

  test('deux chiffres : « 00 » à « 10 » et dès « 28 » masqués', () async {
    for (final d in ['12/03/00', '12/03/08', '12/03/10', '12/03/28']) {
      expect((await Ecluse.redact('Mme Zorvor ($d)')).maskedText,
          isNot(contains(d)));
    }
  });

  test('deux chiffres : « 11 » à « 27 » lisibles (arbitrage du pilote)',
      () async {
    for (var a = 11; a <= 27; a++) {
      final d = '12/03/$a';
      expect((await Ecluse.redact('Mme Zorvor, $d')).maskedText, contains(d),
          reason: d);
    }
  });

  group('colonne de date qui n’est pas une naissance : lisible', () {
    const entetes = [
      'Date d’admission',
      "Date d'entrée",
      'Entrée',
      'Sortie',
      'Date de sortie',
      'Vaccin',
      'Date de vaccination',
      'Échéance',
      "DATE D'ÉCHÉANCE",
      'Fin de contrat',
      'Date de signature',
      'Dernière visite',
      'Prochain rendez-vous',
      'Admis le',
      'Date de sortie prévue',
      "Date d'entrée en établissement",
      'Entrée (jj/mm/aaaa)',
      'Intervention',
    ];
    for (final sep in ['\t', ',']) {
      test(sep == ',' ? 'CSV à virgules' : 'tabulations', () async {
        for (final entete in entetes) {
          final texte = 'Nom$sep$entete\n'
              'Zorvor Julie${sep}12/03/2008\n'
              'Balzuc Paul${sep}04/11/1998';
          final r = await Ecluse.redact(texte);
          expect(r.maskedText, contains('12/03/2008'), reason: texte);
          expect(r.maskedText, contains('04/11/1998'), reason: texte);
          expect(r.maskedText, isNot(contains('Zorvor')), reason: texte);
        }
      });
    }

    test('une cellule avec heure ou mention reste lisible', () async {
      for (final sep in ['\t', ',']) {
        for (final suite in [
          ' 14:00',
          ' 14h',
          '.',
          ';',
          ' (prévue)',
          ' matin',
          ' - MCO',
          ' J+2',
          ' ?',
          ' au 14/03/2008',
        ]) {
          final texte = 'Nom${sep}Entrée\nZorvor Julie${sep}12/03/2008$suite';
          expect((await Ecluse.redact(texte)).maskedText,
              contains('12/03/2008$suite'),
              reason: texte);
        }
      }
    });

    test('la dispense s’arrête avec le tableau', () async {
      for (final texte in [
        'Nom\tEntrée\nZorvor Julie\t12/03/2008\n\nBalzuc Paul\t04/11/1948',
        'Nom\tEntrée\nZorvor Julie\t12/03/2008\nFin de liste.\n'
            'Balzuc Paul\t04/11/1948',
        'Nom\tDate\nBalzuc Paul\t04/11/1948',
        'Nom\tNé à l’entrée\nBalzuc Paul\t04/11/1948',
        'Bonjour, voici l’entrée\nM. Balzuc, 04/11/1948',
        // Sonde de #2554 : une prose à virgule n'est pas un en-tête.
        'Bonjour, départ\nM. Balzuc, 04/11/1948 dort.',
        'Compte rendu, visite\nM. Balzuc, 04/11/1948 est agité.',
        'Après le repas, sortie\nM. Balzuc, 04/11/1948 dort.',
        'Bonjour\tdépart\nM. Balzuc\t04/11/1948',
        'Objet : suivi, date de sortie\r\nM. Balzuc, 04/11/1948',
        'Merci, signature\nMme Zorvor, 12/03/1947 sort.\n'
            'M. Balzuc, 04/11/1948 mange.',
        'Nom\tDate (jj/mm/aaaa)\nBalzuc Paul\t04/11/1948',
        'Patient, sortie\nM. Balzuc, 04/11/1948 dort.',
        'Patient, sortie\nM. Zorvor, 12/03/1947 sort.\n'
            'M. Balzuc, 04/11/1948 mange.',
      ]) {
        expect((await Ecluse.redact(texte)).maskedText,
            isNot(contains('04/11/1948')),
            reason: texte);
      }
    });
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

import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1075 : en capitales, les mots ordinaires qui suivent un nom étaient
/// masqués avec lui (« M. QUORVAUX REFUSE » devenait « [NOM_1] »).
void main() {
  Future<String> masque(String t, {Dossier? d}) async =>
      (await Ecluse.redact(t, dossier: d)).maskedText;

  // 200 patronymes inventés.
  final noms = [
    for (final a in const [
      'DRO', 'ZAV', 'QUOR', 'KER', 'BRE', 'MALV', 'TRIV', 'GOUL', 'PLOUZ', //
      'VERD', 'SORB', 'CHAMB', 'FLOCH', 'GRIMB', 'HOUV', 'LANDR', 'MORV', //
      'NOUV', 'PERR', 'RIOU',
    ])
      for (final b in const [
        'AZEC', 'ELVAN', 'IMARD', 'OUVEC', 'ANQUIN', 'EDOUX', 'ILLEC', //
        'ORVAN', 'UCHET', 'YVEC',
      ])
        '$a$b',
  ];

  const ordinaires = [
    'REFUSE', 'TOUSSE', 'CONSTIPÉE', 'DÉSORIENTÉ', 'SOMNOLENT', //
    'HOSPITALISÉ', 'ABSENTE', 'CHUTE', 'PLEURE', 'REGARDE',
  ];

  test('200 noms : le mot ordinaire de fin est rendu, le nom masqué', () async {
    final rates = <String>[];
    for (var i = 0; i < noms.length; i++) {
      final mot = ordinaires[i % ordinaires.length];
      final sortie = await masque('M. ${noms[i]} $mot.');
      if (sortie.contains(noms[i]) || !sortie.contains(' $mot.')) {
        rates.add(sortie);
      }
    }
    expect(rates, isEmpty);
  });

  test('un second nom derrière le mot reste masqué', () async {
    final clairs = <String>[];
    for (var i = 0; i < noms.length; i++) {
      final second = noms[(i + 7) % noms.length];
      for (final t in [
        'M. ${noms[i]} REFUSE $second.',
        'M. ${noms[i]} $second.',
        'MME ${noms[i]} ABSENTE $second',
        'M. LE ${noms[i]} TOUSSE.',
        'MME DE ${noms[i]} CHUTE.',
      ]) {
        final sortie = await masque(t);
        if (sortie.contains(noms[i])) clairs.add(sortie);
        if (t.contains(second) && sortie.contains(second)) clairs.add(sortie);
      }
    }
    expect(clairs, isEmpty);
  });

  test('derrière une particule, le mot est le nom', () async {
    for (final t in ['MME LE REFUSE.', 'M. DE CHUTE.', 'MME NÉE ABSENTE.']) {
      final dernier = t.split(' ').last.replaceAll('.', '');
      expect(await masque(t), isNot(contains(dernier)), reason: t);
    }
  });

  test('nom déjà connu, texte et dossier', () async {
    final d = Dossier();
    final un = await masque('MME ${noms[0]} ABSENTE.', d: d);
    expect(un, isNot(contains(noms[0])));
    final deux =
        await masque('${noms[0]} CONSTIPÉE. Mme ${noms[0]} dort.', d: d);
    expect(deux, isNot(contains(noms[0])));
    // Dans un dossier, rien n'est rendu : la suite de la mention sert à
    // apprendre le nom.
    expect(deux, isNot(contains('CONSTIPÉE.')));
  });

  test('un mot annoncé comme nom ailleurs dans le texte reste masqué',
      () async {
    final sortie = await masque('M. CHUTE PASSE. MME ${noms[0]} CHUTE.');
    expect(sortie, isNot(contains('CHUTE')));
  });

  test('« A » auxiliaire est rendu, le conjoint reste masqué', () async {
    for (final nom in noms.take(50)) {
      final sortie = await masque('DOSSIER DE $nom EP HÉLÈNE A ÉTÉ REÇU.');
      expect(sortie, isNot(contains(nom)));
      expect(sortie, isNot(contains('HÉLÈNE')));
      expect(sortie, contains(' A ÉTÉ '), reason: sortie);
    }
  });

  test('aucun mot rendu lisible n\'est un nom ni un prénom de l\'INSEE',
      () async {
    String sansAccent(String m) => m.toLowerCase().replaceAllMapped(
        RegExp('[àâäéèêëîïôöùûüç]'),
        (x) => 'aaaeeeeiioouuuc'['àâäéèêëîïôöùûüç'.indexOf(x[0]!)]);
    final candidats = {
      for (final m in NameDetector.motsOrdinairesEnFinPourTest) sansAccent(m),
    };
    final portes = <String>{};
    for (final fichier in const [
      'patronymes_effectifs.tsv.gz',
      'first_names_effectifs.tsv.gz',
    ]) {
      final lignes = utf8.decode(gzip.decode(
          File('../ecluse_reference/assets/$fichier').readAsBytesSync()));
      for (final ligne in const LineSplitter().convert(lignes)) {
        final nom = sansAccent(ligne.split('\t').first);
        if (candidats.contains(nom)) portes.add(nom);
      }
    }
    expect(candidats, isNotEmpty);
    expect(portes, isEmpty);
  });

  test('P2-1165 : les vingt-deux régressions de la sonde restent masquées',
      () async {
    final entrees = [
      for (final mot in ['REFUSE', 'ABSENTE', 'CONSTIPÉ'])
        for (final barre in ['/', ' / ', '/ ', '\u00A0/\u00A0'])
          'M. KERVAZEC $mot${barre}DROAZEC.',
      'M. KERVAZEC REFUSE/TRIVELVAN.',
      'MME KERVAZEC ABSENTE/DROAZEC PRÉSENTE.',
      'TRANSMISSION : MME KERVAZEC AGITÉE/DROAZEC CALME',
      'M. KERVAZEC CHUTE/DROAZEC.',
      'M. KERVAZEC NUIT/DROAZEC.',
    ];
    for (final t in entrees) {
      final s = await masque(t);
      expect(s, isNot(contains('DROAZEC')), reason: t);
      expect(s, isNot(contains('TRIVELVAN')), reason: t);
    }
    for (final (t, secret) in [
      ('M. MC CHUTE.', 'CHUTE'),
      ('M. BA HIER.', 'HIER'),
      ('M. GRAND ACCUEIL.', 'ACCUEIL'),
      ('MME KERVAZEC ASSIS', 'ASSIS'),
    ]) {
      expect(await masque(t), isNot(contains(secret)), reason: t);
    }
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/verbes_conjugues.dart';
import 'package:test/test.dart';

/// P2-1140 : en capitales, la reprise d'un patronyme établi emportait le verbe :
/// « QUORVAUX REFUSE LA TOILETTE » devenait « [NOM] LA TOILETTE ».
void main() {
  // 200 patronymes inventés.
  final noms = [
    for (final a in const [
      'DRO', 'ZAV', 'QUOR', 'KER', 'BRE', 'MALV', 'TRIV', 'GOUL', 'PLOUZ', //
      'VERD', 'SORB', 'CHAMB', 'FLOCH', 'GRIMB', 'HOUV', 'LANDR', 'MORV', //
      'NOUV', 'PERR', 'RIOU',
    ])
      for (final b in const [
        'OUVIER', 'ILLEC', 'ELLOU', 'AUDIN', 'EREAU', //
        'ONNEC', 'ASSOT', 'UCHARD', 'IVAUX', 'ELLET',
      ])
        '$a$b',
  ];
  String titre(String n) => n[0] + n.substring(1).toLowerCase();

  const consignes = [
    'REFUSE LA TOILETTE.',
    'RAPPELLE.',
    'RAPPELLERA DEMAIN.',
    'TOUSSE BEAUCOUP.',
    'PLEURE AU REPAS.',
    'VOMIT BEAUCOUP.',
    'RENTRE LUNDI.',
    'NE DORT PAS.',
    'SE PLAINT DU DOS.',
    'VEUT SORTIR.',
  ];

  // Cinq façons d'établir le nom : dans le texte, ou par le dossier.
  Future<String> lis(int forme, String nom, String phrase) async {
    Dossier? dossier;
    var texte = phrase;
    switch (forme) {
      case 0:
        texte = 'Mme ${titre(nom)} est là. $phrase';
      case 1:
        texte = 'PATIENT : PAUL $nom\n$phrase';
      case 2:
        texte = 'M. $nom.\n$phrase';
      case 3:
        dossier = Dossier();
        await Ecluse.redact('Mme ${titre(nom)} est là.', dossier: dossier);
      case 4:
        dossier = Dossier();
        await Ecluse.redact('PATIENT : PAUL $nom', dossier: dossier);
    }
    return (await Ecluse.redact(texte, dossier: dossier)).maskedText;
  }

  test('200 consignes : le verbe reste, aucun nom en clair', () async {
    final entamees = <String>[];
    for (var i = 0; i < noms.length; i++) {
      final phrase = '${noms[i]} ${consignes[i % consignes.length]}';
      // Par le dossier seul, le nom sans verbe n'est pas toujours repris :
      // seules les formes écrites dans le texte sont exigées ici.
      final sortie = await lis(i % 3, noms[i], phrase);
      expect(sortie, isNot(contains(noms[i])));
      if (!sortie.endsWith(' ${consignes[i % consignes.length]}')) {
        entamees.add(phrase);
      }
    }
    expect(entamees, isEmpty);
  });

  test('par le dossier : aucun nom en clair, ni dans la pièce suivante',
      () async {
    for (var i = 0; i < 40; i++) {
      for (final forme in [3, 4]) {
        final sortie =
            await lis(forme, noms[i], '${noms[i]} REFUSE LA TOILETTE.');
        expect(sortie, isNot(contains(noms[i])));
      }
      final dossier = Dossier();
      await Ecluse.redact('M. ${noms[i]}.\n${noms[i]} REFUSE LA TOILETTE.',
          dossier: dossier);
      final suite = await Ecluse.redact(
          'M. ${noms[i]} REVIENT. Il ne faut pas la lever, il refuse.',
          dossier: dossier);
      expect(suite.maskedText, isNot(contains(noms[i])));
      expect(suite.maskedText, contains('refuse'));
      expect(suite.maskedText, contains('ne faut pas la lever'));
    }
  });

  test('au doute, le mot reste masqué', () async {
    for (final (texte, secret) in [
      // Verbe qui est aussi un patronyme.
      ('M. QUORVAUX. QUORVAUX MARCHE AVEC AIDE.', 'MARCHE'),
      ('M. QUORVAUX. QUORVAUX DORT MAL.', 'DORT'),
      // Un mot inconnu suit : peut-être un nom de plus.
      ('M. QUORVAUX. QUORVAUX REFUSE BRELARD', 'REFUSE'),
      // Le mot est aussi écrit comme un nom ailleurs.
      ('Mme Quorvaux Rappelle est là. QUORVAUX RAPPELLE.', 'RAPPELLE'),
      // Aucun nom établi devant.
      ('PATIENT : ZAVRILLEC RAPPELLE', 'RAPPELLE'),
    ]) {
      final sortie = (await Ecluse.redact(texte)).maskedText;
      expect(sortie, isNot(contains(secret)), reason: texte);
    }
  });

  test('P2-1164 : libellé, titre, fonction, prénom seul : rien n’est rendu',
      () async {
    const avant = [
      'PATIENT : ', 'Nom : ', 'NOM ET PRÉNOM : ', 'Dr ', 'Dr. ', 'Docteur ', //
      'Pr ', 'Prof. ', 'Me ', 'Maître ', 'Infirmière ', 'IDE ', 'Sœur ', //
      'Famille ', 'Enfant ', 'Patiente ', 'Curateur : ', 'Tuteur : ', //
      'Médecin traitant : ', 'Contact : ', 'Aidant : ', 'Signé : ', //
      'Son fils ', 'Personne à prévenir : ', 'Nom :\n', 'BRELARD ',
    ];
    for (final a in avant) {
      final sortie = (await Ecluse.redact('M. QUORVAUX.\n${a}QUORVAUX TOUSSE.'))
          .maskedText;
      expect(sortie, isNot(contains('TOUSSE')), reason: a);
    }
    for (final suite in [
      ' CE MATIN', ' DE BESANÇON', ', né le 03/04/1950', ' LE GOFF', //
      ' DE LA MOTTE', ' DU BREL', ' 75 ANS', ', 75 ANS', //
      '\n12 rue des Lilas\n25000 Besançon', ' BRELARD',
    ]) {
      final sortie =
          (await Ecluse.redact('M. QUORVAUX.\nQUORVAUX TOUSSE$suite'))
              .maskedText;
      expect(sortie, isNot(contains('TOUSSE')), reason: suite);
    }
    expect(
        (await Ecluse.redact('M. Paul Zavrillec vient.\nPAUL TOUSSE.'))
            .maskedText,
        isNot(contains('TOUSSE')));
  });

  test('P2-1164 : un mot masqué ne redevient jamais lisible', () async {
    for (final premiere in [
      'Nom : TOUSSE',
      'Nom : QUORVAUX TOUSSE',
      'PATIENT : PAUL QUORVAUX TOUSSE',
      'Mme Tousse est là.',
    ]) {
      final dossier = Dossier();
      final a = await Ecluse.redact(premiere, dossier: dossier);
      expect(a.maskedText.toUpperCase(), isNot(contains('TOUSSE')),
          reason: premiere);
      final b = await Ecluse.redact('M. QUORVAUX.\nQUORVAUX TOUSSE.',
          dossier: dossier);
      expect(b.maskedText, isNot(contains('TOUSSE')), reason: premiere);
    }
    expect(
        (await Ecluse.redact(
                'mme quorvaux tousse vient.\nM. QUORVAUX.\nQUORVAUX TOUSSE.'))
            .maskedText,
        isNot(contains('TOUSSE.')));
  });

  test('tout verbe porté comme nom de famille est écarté', () {
    final connus = <String>{
      for (final ligne in utf8
          .decode(gzip.decode(
              File('../ecluse_reference/assets/patronymes_effectifs.tsv.gz')
                  .readAsBytesSync()))
          .split('\n'))
        if (!ligne.startsWith('#') && ligne.contains('\t'))
          _plie(ligne.split('\t').first),
    };
    final ecartes = {
      for (final v in NameDetector.verbesPortesCommeNomPourTest) _plie(v),
    };
    expect([
      for (final v in {
        ...NameDetector.verbesDeSoinPourTest,
        ...verbesConjuguesCourants,
      })
        if (connus.contains(_plie(v)) && !ecartes.contains(_plie(v))) v
    ], isEmpty);
  });

  test('le coût suit la longueur du texte', () async {
    Future<int> duree(int n) async {
      final texte = [
        for (var i = 0; i < n; i++)
          'M. ${noms[i % noms.length]}. ${noms[i % noms.length]} REFUSE LA '
              'TOILETTE.',
      ].join('\n');
      final montre = Stopwatch()..start();
      await Ecluse.redact(texte);
      return montre.elapsedMicroseconds;
    }

    await duree(20);
    final petit = await duree(100);
    final grand = await duree(400);
    expect(grand, lessThan(petit * 12 + 500000));
  });
}

String _plie(String mot) {
  const sans = {
    'à': 'a', 'â': 'a', 'ç': 'c', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
    'î': 'i', 'ï': 'i', 'ô': 'o', 'ö': 'o', 'û': 'u', 'ù': 'u', 'ü': 'u',
  };
  return mot
      .toLowerCase()
      .split('')
      .map((c) => sans[c] ?? c)
      .join()
      .replaceAll('œ', 'oe')
      .toUpperCase();
}

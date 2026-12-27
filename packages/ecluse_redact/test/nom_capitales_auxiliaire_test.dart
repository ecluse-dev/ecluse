import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1334 (reprise de P2-1218) : « MME MARTIN A MAL DORMI. » devenait
/// « [NOM_1] DORMI. ». « A », « N’A », « EST » ne sont rendus que devant un
/// participe absent des fichiers INSEE. Noms inventés ou courants, phrases
/// synthétiques.
void main() {
  Future<String> masque(String t, {Dossier? d}) async =>
      (await Ecluse.redact(t, dossier: d)).maskedText;

  const noms = [
    'MARTIN', 'VAURELEC', 'QUENARDIN', 'BRISSELOT', 'GAUDROUX', //
    'DROUVIER', 'MORVANEC', 'PELVIMARD', 'SCARMOBIN', 'LUCIE MARTIN',
  ];
  const suites = [
    'A MAL DORMI CETTE NUIT.', 'A MAL DORMI.', 'A BIEN DORMI.', //
    'A BIEN MANGÉ.', 'A CHUTÉ.', 'A VOMI CE MATIN.', 'A REFUSÉ.',
    'EST SORTIE.', 'EST TOMBÉE.', 'EST REVENU HIER.', 'EST HOSPITALISÉ.',
    'A PRIS SON TRAITEMENT.', 'A ÉTÉ VUE.', 'N’A RIEN DIT.',
    "N'A PAS DORMI.", 'A SOUILLÉ SES DRAPS.', 'A APPELÉ DEUX FOIS.',
    'EST RESTÉE ALITÉE.', 'A BIEN BU.', 'A MAL VÉCU LA VISITE.',
  ];

  test('200 phrases : la moitié au moins des mots avalés est rendue', () async {
    var avales = 0;
    for (final nom in noms) {
      for (final suite in suites) {
        final sortie = await masque('MME $nom $suite');
        for (final mot in suite.split(' ')) {
          if (!sortie.contains(mot)) avales++;
        }
        for (final mot in nom.split(' ')) {
          expect(sortie, isNot(contains(mot)), reason: suite);
        }
      }
    }
    // 231 / 630 sur main 393b9397 (mesure de #1806).
    expect(avales, lessThanOrEqualTo(231 ~/ 2));
  });

  test('200 noms de deux mots en capitales : entièrement masqués', () async {
    const premiers = [
      'MARTIN', 'BERNARD', 'DUBOIS', 'ROUSSEL', 'VAURELEC', 'LEFORT', //
      'MARCHAND', 'PICARD', 'CHARPENTIER', 'LUCIE', 'ROSE', 'CLAIRE', 'JEAN',
      'PIERRE', 'GAUDROUX', 'MORVANEC', 'BARBIER', 'MEUNIER', 'LEMOINE', 'ROY',
    ];
    const seconds = [
      'DROUVIER', 'QUORVAUX', 'ANDRÉ', 'BARRÉ', 'CARRÉ', 'MAL', 'BIEN', //
      'DUPRÉ', 'DORMY', 'SORTAIS',
    ];
    for (final a in premiers) {
      for (final b in seconds) {
        expect(await masque('MME $a $b.'), '[NOM_1].', reason: '$a $b');
      }
    }
  });

  test('participe qui est aussi un nom : l’auxiliaire reste masqué', () async {
    for (final texte in const [
      'MME TRAN A VENU, NÉE LE 12/03/1950',
      'NOM : MME MARTIN A LU\nCHAMBRE 12',
      'PATIENTE : MME DURAND A MORT - 25000 BESANÇON',
      'MME TRAN A PORTÉ, 12 RUE DES LILAS',
      'M. JEAN A BU, 25000 BESANÇON',
      'MADAME MARTIN A VU (CHAMBRE 4)',
    ]) {
      expect(await masque(texte), isNot(matches(r'\] A ')), reason: texte);
    }
    for (final p in const [
      'LU', 'BU', 'NÉ', 'EU', 'SU', 'PU', 'DÛ', 'HAÏ', 'MORT', 'VENU', //
      'VU', 'DIT', 'FAIT', 'PRIS', 'MIS', 'TENU', 'PARU', 'JOINT', 'CONNU',
      'CUIT', 'PEINT', 'SAISI', 'PARTI', 'PORTÉ', 'LAVÉ', 'GARDÉ', 'COUCHÉ',
      'PASSÉ', 'MARQUÉ', 'TOMBÉ', 'ARRIVÉ', 'MANGÉ',
    ]) {
      expect(NameDetector.participeRenduPourTest(p.toLowerCase()), isFalse,
          reason: p);
    }
  });

  test('aucune forme rendue ne figure aux fichiers INSEE', () {
    String plie(String s) {
      var r = s.toLowerCase().replaceAll('œ', 'oe').replaceAll('æ', 'ae');
      const de = 'àâäáéèêëîïíôöóùûüúçñÿ', vers = 'aaaaeeeeiiiooouuuucny';
      for (var i = 0; i < de.length; i++) {
        r = r.replaceAll(de[i], vers[i]);
      }
      return r;
    }

    final noms = <String>{};
    for (final f in ['patronymes_effectifs', 'first_names_effectifs']) {
      final octets = File('../ecluse_reference/assets/$f.tsv.gz');
      for (final l in utf8.decode(gzip.decode(octets.readAsBytesSync())).split(
            '\n',
          )) {
        if (l.startsWith('#')) continue;
        final n = plie(l.split('\t').first);
        noms
          ..add(n)
          ..addAll(n.split(RegExp(r"[ '\-]+")));
      }
    }
    final rendus = NameDetector.participesCandidatsPourTest
        .where(NameDetector.participeRenduPourTest)
        .toList();
    expect(rendus.length, greaterThan(1000));
    expect(rendus.where((p) => noms.contains(plie(p))), isEmpty);
  });

  test('patronyme en É ou prénom derrière « A » : rien n’est rendu', () async {
    for (final texte in const [
      'M. DUPONT A ANDRÉ.',
      'M. DUPONT A RENÉ.',
      'MME VAURELEC A MARTIN.',
      'M. DUPONT A DUPRÉ.',
      'M. DUPONT A CARRÉ.',
    ]) {
      expect(await masque(texte), matches(r'^(M\. |MME )?\[NOM_1\]\.$'),
          reason: texte);
    }
  });

  test('dossier : aucun nom démasqué à la pièce suivante', () async {
    for (final nom in noms) {
      final d = Dossier();
      await masque('MME $nom A MAL DORMI.', d: d);
      final sortie = await masque('$nom RAPPELLERA DEMAIN.', d: d);
      expect(sortie, isNot(contains(nom.split(' ').last)), reason: nom);
    }
  });
}

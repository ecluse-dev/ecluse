import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1250 (décision 318) : un intitulé de poste derrière un métier n'est pas
/// un nom. Textes inventés.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  test('un intitulé derrière un métier reste lisible', () async {
    for (final texte in const [
      'Le poste de médecin Pédiatrie reste vacant.',
      'Psychologue Addictologie.',
      'Éducateur Remplaçant.',
      'Infirmière Expérimenté.',
      'Directeur Adjoint.',
      // Vocabulaire courant, hors de la liste des intitulés.
      'Psychologue Changement.',
    ]) {
      expect(await masque(texte), texte, reason: texte);
    }
  });

  test('derrière un numéro de chambre, rien ne change', () async {
    // Sonde de #1824 : les intitulés ne sont écartés que derrière un métier.
    for (final (texte, attendu) in const [
      ('Ch 12 Pédiatrie Quorvaux : RAS.', 'Ch 12 [NOM_1] : RAS.'),
      ('Chambre 34 Quorvaux Addictologie : RAS.', 'Chambre 34 [NOM_1] : RAS.'),
      (
        'lit 4 Quorvaux Sécurité : barrières mises.',
        'lit 4 [NOM_1] : barrières mises.'
      ),
      ('ch7 Oncologie Brelard : douloureux.', 'ch7 [NOM_1] : douloureux.'),
    ]) {
      expect(await masque(texte), attendu, reason: texte);
    }
  });

  test('un nom derrière un métier reste masqué, même homonyme d’un poste',
      () async {
    // « Long », « Court », « Greffier » sont au fichier des noms ; « Retraite »
    // n'y est que derrière « Le ».
    for (final nom in const [
      'Quorvaux', 'Long', 'Court', 'Greffier', 'Le Retraité', //
      'Quorvaux-Accueil', 'Da Changement',
    ]) {
      final texte = "L'infirmière $nom a fait le pansement.";
      expect(await masque(texte), isNot(contains(nom)), reason: texte);
    }
  });

  test('aucun intitulé écarté n’est au fichier des noms', () {
    String cle(String s) => s
        .toLowerCase()
        .replaceAll(RegExp('[àâä]'), 'a')
        .replaceAll(RegExp('[éèêë]'), 'e')
        .replaceAll(RegExp('[îï]'), 'i')
        .replaceAll(RegExp('[ôö]'), 'o')
        .replaceAll(RegExp('[ùûü]'), 'u')
        .replaceAll('ç', 'c');
    final noms = <String>{};
    final fichier =
        File('../ecluse_reference/assets/patronymes_effectifs.tsv.gz');
    for (final l in const LineSplitter()
        .convert(utf8.decode(gzip.decode(fichier.readAsBytesSync())))) {
      if (l.startsWith('#')) continue;
      final nom = cle(l.split('\t').first);
      noms
        ..add(nom)
        ..addAll(nom.split(RegExp('[ \'’-]')));
    }
    final source = File('lib/src/heuristics/metier_patronyme_detector.dart')
        .readAsStringSync();
    final bloc = RegExp(r'_intitulesDePoste =(.*?)\.split', dotAll: true)
        .firstMatch(source)![1]!;
    final mots = [
      for (final m in RegExp("'([^']*)'").allMatches(bloc))
        ...m[1]!.split(' ').where((w) => w.isNotEmpty),
    ];
    expect(mots.length, greaterThan(100));
    expect(mots.where(noms.contains), isEmpty);
  });
}

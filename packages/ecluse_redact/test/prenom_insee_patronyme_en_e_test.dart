import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-877 (spec `agent/specs/P2-847.md`, fiche C) : derrière un prénom connu
/// du seul fichier de l'INSEE (« Solène », « Josiane »), un patronyme en
/// « -é » était pris pour un participe et partait en clair. Noms synthétiques.
void main() {
  Future<List<String>> noms(String texte) async => [
        for (final e
            in PrenomInseeDetector(PrenomsInsee.integre()).detect(texte))
          texte.substring(e.start, e.end)
      ];

  for (final paire in [
    'Solène Dupré',
    'Josiane Carré',
    'Solène DUPRÉ',
    'Solène Allard-Dupré',
    'Josiane Barrés',
    'Solène Vallée',
    'Josiane Lavallée',
    'Solène\u00A0Ferré',
    // Patronymes qui sont aussi des participes : jamais dans la liste.
    'Josiane Marié',
    'Solène Levé',
    'Josiane Arrivé',
  ]) {
    test('masqué et restauré : $paire', () async {
      final texte = 'Vu $paire ce matin.';
      expect(await noms(texte), [paire]);
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, 'Vu [NOM_1] ce matin.');
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  for (final phrase in [
    'Solène Hospitalisée hier.',
    'Josiane Décédé.',
    'Solène Décédée.',
    'Josiane Transférés.',
    'Solène HOSPITALISÉE hier.',
    'Josiane Orientée vers le service.',
    'Josiane Université.',
    'Faustine Arrivée.',
    'Solène Fatiguée.',
  ]) {
    test('participe ou nom commun laissé lisible : $phrase', () async {
      // P2-914 : le prénom seul reste masqué.
      expect(await noms(phrase), [phrase.split(' ').first]);
    });
  }

  // Deux paires partagent un mot : rendues entières, la résolution des
  // chevauchements n'en gardait qu'une et « Allard », masqué avant P2-877,
  // repartait en clair. Derrière une civilité, même exigence.
  for (final texte in [
    'Vu Josiane Santé Allard.',
    'Patient France Santé Allard.',
    'Dr Solène Vallée Josiane Santé Allard.',
  ]) {
    test('aucun mot masqué avant ne repasse en clair : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains('Allard')));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  test('positions : la paire en « -é » ne rend que ce qu\'elle ajoute',
      () async {
    expect(await noms('Vu Josiane Santé Allard.'), ['Josiane', 'Santé Allard']);
  });

  test('aucune forme de la liste n\'est un patronyme du fichier de l\'INSEE',
      () {
    String plie(String s) =>
        s.replaceAll('é', 'e').replaceAll('è', 'e').toUpperCase();
    final patronymes = {
      for (final l in utf8
          .decode(gzip.decode(
              File('../ecluse_reference/assets/patronymes_effectifs.tsv.gz')
                  .readAsBytesSync()))
          .split('\n'))
        if (l.isNotEmpty && !l.startsWith('#')) l.split('\t').first
    };
    final fautifs = [
      for (final base in PrenomInseeDetector.motsEnE)
        for (final forme in [base, '${base}s', '${base}e', '${base}es'])
          if (patronymes.contains(plie(forme))) forme,
      for (final forme in PrenomInseeDetector.formesEnE)
        if (patronymes.contains(plie(forme))) forme
    ];
    expect(patronymes, contains('DUPRE'));
    expect(fautifs, isEmpty);
  });
}

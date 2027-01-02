// P2-1878 : intitulés français abrégés ou collés (« dossier_no », « pat_num »,
// « nom_agent », « dt_nais »). Les 20 valeurs d'une colonne restaient en clair.
import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

Future<String> _masque(String texte) async {
  final r = await Ecluse.redact(texte);
  expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  return r.maskedText;
}

Future<void> _aucunEnClair(String intitule, List<String> valeurs) async {
  for (final sep in const [';', ',', '\t']) {
    final masque = await _masque(
        '$intitule${sep}statut\n${valeurs.map((v) => '$v${sep}actif').join('\n')}');
    expect(valeurs.where(masque.contains), isEmpty, reason: '$intitule $sep');
    expect(masque.split('\n').first, '$intitule${sep}statut');
  }
}

void main() {
  test('50 numéros par intitulé, aucun en clair', () async {
    final alea = Random(1878);
    for (final intitule in const [
      'dossier_no', 'IPPNumber', 'pat_num', 'NumPat', 'ref_salarie', //
    ]) {
      await _aucunEnClair(intitule,
          [for (var i = 0; i < 50; i++) '${100000 + alea.nextInt(900000)}']);
    }
  });

  test('50 noms sous « nom_agent », aucun en clair', () async {
    const debuts = [
      'Zor',
      'Bal',
      'Nev',
      'Quer',
      'Vau',
      'Mor',
      'Tav',
      'Gri',
      'Pel',
      'Hur'
    ];
    const fins = ['vor', 'zuc', 'ranz', 'tin', 'drin'];
    await _aucunEnClair('nom_agent', [
      for (final d in debuts)
        for (final f in fins) '$d$f',
    ]);
  });

  test('50 dates sous « dt_nais », aucune en clair', () async {
    final alea = Random(1878);
    await _aucunEnClair('dt_nais', [
      for (var i = 0; i < 50; i++)
        '${10 + alea.nextInt(18)}/0${1 + alea.nextInt(9)}/${1930 + alea.nextInt(80)}',
    ]);
  });

  test('les colonnes voisines ne changent pas', () async {
    for (final texte in const [
      'Référence produit;statut\n482137;actif',
      'num_lot;statut\n482137;actif',
      'nom_service;statut\nBlanchisserie;actif',
      'dt_entree;statut\n12/03/2026;actif',
    ]) {
      expect(await _masque(texte), texte);
    }
  });
}

import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1073 : seconde mention d'un second nom simple en capitales, dans le même
// texte et dans la pièce suivante. Noms inventés, graine fixe.

const _debuts = ['QUOR', 'ZAV', 'BREL', 'DROU', 'VERD', 'MALV', 'AUBR', 'ORV'];
const _fins = [
  'VAUX', 'RILLEC', 'ARD', 'VIER', 'ELLET', 'AINEAU', 'OUX', 'ANT', //
];
const _suffixes = ['', 'IN', 'OT', 'EAU'];
const _annonces = [
  'SA FEMME', 'SON FILS', 'SA SŒUR', 'SON FRÈRE', 'SON MARI', 'SA FILLE', //
];

List<String> _noms(int graine, int n) {
  final r = Random(graine);
  final noms = <String>{};
  while (noms.length < n) {
    noms.add('${_debuts[r.nextInt(8)]}${_fins[r.nextInt(8)]}'
        '${_suffixes[r.nextInt(4)]}');
  }
  return noms.toList();
}

Future<String> _masque(String texte, [Dossier? dossier]) async =>
    (await Ecluse.redact(texte, dossier: dossier)).maskedText;

void main() {
  final noms = _noms(1073, 200);

  test('200 noms × 6 annonces : texte et pièce suivante', () async {
    var texte = 0;
    var piece = 0;
    for (final annonce in _annonces) {
      for (final nom in noms) {
        final dossier = Dossier();
        final premier = await _masque(
            '$annonce $nom, VU CE JOUR. $nom RAPPELLERA.', dossier);
        if (premier.contains(nom)) texte++;
        if ((await _masque('$nom RAPPELLERA.', dossier)).contains(nom)) piece++;
      }
    }
    expect((texte, piece), (0, 0));
  });

  test('derrière « NÉE », « ÉPOUSE », « VEUVE »', () async {
    var clairs = 0;
    for (final annonce in ['NÉE', 'ÉPOUSE', 'VEUVE']) {
      for (final nom in noms) {
        final dossier = Dossier();
        final premier = await _masque(
            'MME VERDELLET ODILE $annonce $nom. $nom RAPPELLERA.', dossier);
        final suivant = await _masque('$nom RAPPELLERA.', dossier);
        if ('$premier $suivant'.contains(nom)) clairs++;
      }
    }
    expect(clairs, 0);
  });

  test('un second nom juste derrière, un nom déjà connu ailleurs', () async {
    final autres = _noms(3701, 200);
    var clairs = 0;
    for (var i = 0; i < 200; i++) {
      final nom = noms[i];
      final autre = autres[i];
      if (nom == autre) continue;
      for (final phrase in [
        'SA FEMME $nom, $autre RAPPELLE. $nom RAPPELLERA.',
        'MME $autre, VUE. SON FILS $nom, VU. $nom ET $autre RAPPELLERONT.',
        'M. $nom PASSE. SA SŒUR $nom, VUE. $nom RAPPELLERA.',
      ]) {
        final dossier = Dossier();
        final sorties = '${await _masque(phrase, dossier)} '
            '${await _masque('$nom RAPPELLERA.', dossier)}';
        if (sorties.contains(nom)) clairs++;
        if (phrase.startsWith('MME $autre') && sorties.contains(autre)) {
          clairs++;
        }
      }
    }
    expect(clairs, 0);
  });

  test('mot courant, métier en prose, majuscule manquante : rien d’appris',
      () async {
    for (final texte in [
      'SON FILS HOSPITALISÉ. HOSPITALISÉ HIER.',
      'SA FILLE PRÉSENTE. PRÉSENTE CE JOUR.',
      'SON MARI ABSENT. ABSENT CE MATIN.',
    ]) {
      expect(await _masque(texte), texte);
    }
    final r = await _masque(
      'SA FEMME MARCHAND, VUE. Passer chez le marchand.',
    );
    expect(r, contains('chez le marchand'));
  });

  test('200 témoins en capitales : inchangés', () async {
    const sujets = [
      'LE REPAS', 'LE TRAITEMENT', 'LA CHAMBRE', 'LE BILAN', 'LA SORTIE', //
      'LE RENDEZ-VOUS', 'LA TOILETTE', 'LE SOMMEIL', 'LA MARCHE', 'LE POIDS',
    ];
    const suites = [
      'EST PRÉVU À MIDI.', 'RESTE STABLE.', 'EST À REVOIR DEMAIN.', //
      'SE PASSE BIEN.', 'EST NOTÉ AU DOSSIER.',
    ];
    const familles = ['SON FILS', 'SA FEMME', 'SA FILLE', 'SON MARI'];
    var changes = 0;
    for (var i = 0; i < 200; i++) {
      final texte = '${familles[i % 4]} APPELLE. ${sujets[i % 10]} '
          '${suites[(i ~/ 10) % 5]}';
      if (await _masque(texte) != texte) changes++;
    }
    expect(changes, 0);
  });

  test('le coût suit la longueur du texte', () async {
    Future<int> duree(int n) async {
      final noms = _noms(n, 200);
      final texte = List.generate(
        n,
        (i) => 'SA FEMME ${noms[i % 200]}, VUE. ${noms[i % 200]} RAPPELLE.',
      ).join(' ');
      final chrono = Stopwatch()..start();
      await Ecluse.redact(texte);
      return chrono.elapsedMilliseconds;
    }

    await duree(20);
    final court = await duree(50);
    final long = await duree(200);
    expect(long, lessThan(max(court, 50) * 16));
  });
}

import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1063 : seconde mention d'un nom à élision ou à particule, en capitales,
// dans le même texte et dans la pièce suivante. Noms inventés, graine fixe.

const _corps = ['QUOR', 'ZAV', 'BREL', 'DROU', 'VERD', 'MALV', 'AUBR', 'ORV'];
const _fins = ['VAUX', 'RILLEC', 'ARD', 'VIER', 'ELLET', 'AINE', 'OUX', 'ANGE'];
const _voyelle = ['ARVAUD', 'ERMITE', 'ORVELLE', 'ILLOUX', 'ALVERNE'];
const _consonne = ['DIAVE', 'BARVEK', 'GOMBA', 'ZALLA', 'KOUMBA', 'DOUKAR'];
const _particules = [
  'LE ', 'LA ', 'DE ', 'DU ', 'VAN ', 'VAN DER ', 'DE LA ', 'EL ', 'BEN ', //
];
const _annonces = [
  'MME', 'M.', 'SA FEMME', 'SON FILS', 'SA SŒUR', 'VEUVE DE M.', //
];

List<String> _noms() {
  final r = Random(1063);
  String tire(List<String> l) => l[r.nextInt(l.length)];
  return [
    for (var i = 0; i < 200; i++)
      switch (i % 4) {
        0 => '${tire(const ["L'", "D'", 'L’', 'D’'])}${tire(_voyelle)}'
            '${tire(const ['', 'IN', 'ET'])}',
        1 => '${tire(const ["N'", "M'", 'N’', 'M’'])}${tire(_consonne)}'
            '${tire(const ['', 'LI', 'RO'])}',
        _ => '${tire(_particules)}${tire(_corps)}${tire(_fins)}',
      }
  ];
}

/// Le dernier mot du nom, sans son élision : il ne doit plus se lire.
String _coeur(String nom) => nom.split(' ').last.split(RegExp("['’]")).last;

void main() {
  test('200 noms : seconde mention masquée, texte et pièce suivante', () async {
    var texte = 0;
    var piece = 0;
    final noms = _noms();
    for (final annonce in _annonces) {
      for (final nom in noms) {
        final dossier = Dossier();
        final premier = await Ecluse.redact(
          '$annonce $nom, VU CE JOUR. $nom RAPPELLERA.',
          dossier: dossier,
        );
        if (premier.maskedText.contains(_coeur(nom))) texte++;
        final suivant = await Ecluse.redact(
          '$nom RAPPELLERA.',
          dossier: dossier,
        );
        if (suivant.maskedText.contains(_coeur(nom))) piece++;
      }
    }
    expect((texte, piece), (0, 0));
  });

  test('l’apostrophe peut changer d’une mention à l’autre', () async {
    final r = await Ecluse.redact(
      "SA FEMME L'HERMITE, VUE. L’HERMITE RAPPELLERA.",
    );
    expect(r.maskedText, isNot(contains('HERMITE')));
  });

  test('pronom élidé et prose : pas un nom', () async {
    for (final texte in [
      'SA FILLE M’APPELLE CE SOIR.',
      "SON FILS N'ATTEND PLUS.",
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
    final r = await Ecluse.redact(
      'SA FEMME DE LA PLAINE, VUE. Travaux de la plaine de jeux.',
    );
    expect(r.maskedText, contains('de la plaine de jeux'));
  });

  test('le coût suit la longueur du texte', () async {
    Future<int> duree(int n) async {
      final texte = List.generate(
        n,
        (i) => 'MME VAN DER ${_corps[i % 8]}${_fins[(i ~/ 8) % 8]}, VUE. '
            'DE LA SUITE, L’ACCUEIL RAPPELLE.',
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

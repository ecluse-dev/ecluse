import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// « œ » et « Œ » sont hors de la classe de lettres des noms de voie :
/// « 1 rue du Sacré-Cœur » sortait « [ADRESSE_1]œur » (P2-971,
/// `agent/specs/P2-962.md`). Voies et communes génériques.
void main() {
  const numeros = ['1', '12', '3 bis', '45', '128'];
  const voies = [
    'rue du Sacré-Cœur',
    'rue du Cœur',
    'avenue des Sœurs',
    'chemin du Bœuf',
    'impasse des Œillets',
    'boulevard de l’Œuvre',
    'place Rœderer',
    'route de Vandœuvre',
  ];
  const suites = <String>[', 25000 Besançon', ''];
  const gabarits = [
    ('Il habite au ', '.'),
    ('Adresse : ', ''),
    ('Courrier envoyé au ', ' hier.'),
  ];

  final cas = [
    for (var i = 0; i < 200; i++)
      (
        numeros[i % numeros.length],
        voies[i % voies.length],
        suites[(i ~/ 40) % suites.length],
        gabarits[(i ~/ 80) % gabarits.length],
      ),
  ];

  test('voie à « œ » : 200 cas masqués en entier, avec et sans code postal',
      () async {
    var enClair = 0;
    final exemples = <String>[];
    for (final (numero, voie, suite, (avant, apres)) in cas) {
      final adresse = '$numero $voie$suite';
      final texte = '$avant$adresse$apres';
      final r = await Ecluse.redact(texte);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      if (r.maskedText != '$avant[ADRESSE_1]$apres') {
        enClair++;
        if (exemples.length < 5) exemples.add(r.maskedText);
      }
    }
    expect(enClair, 0, reason: exemples.join(' | '));
  });

  test('dossier de deux pièces : l’adresse reste masquée dans les deux',
      () async {
    for (final voie in voies) {
      final dossier = Dossier();
      final texte = 'Il habite au 12 $voie, 25000 Besançon.';
      for (var piece = 0; piece < 2; piece++) {
        final r = await Ecluse.redact(texte, dossier: dossier);
        expect(r.maskedText, 'Il habite au [ADRESSE_1].', reason: voie);
        expect(dossier.restore(r.maskedText), texte);
      }
    }
  });

  // Allongée sur le patronyme, cette adresse le faisait sortir en clair à sa
  // mention suivante : elle reste lue comme avant.
  test('voie au nom d’une personne : la mention suivante reste masquée',
      () async {
    const texte = 'avenue Lœiz Malvaux\n54500 Annœullin\nVu chez Malvaux hier.';
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, isNot(contains('Malvaux')));
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });
}

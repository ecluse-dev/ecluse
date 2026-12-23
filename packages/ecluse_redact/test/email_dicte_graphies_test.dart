import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-956 : e-mail dicté avec « arrobase », « a robase », « tiret », « tiret du
/// bas » ou des virgules de transcription. Données synthétiques.
void main() {
  Future<String> redige(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  const patronymes = [
    'marquin', 'belozeau', 'korarand', 'vauvic', 'trerot', //
    'plozeau', 'zanmin', 'querivic', 'brinaquin', 'gaulot',
  ];
  const prenoms = ['marie', 'julien', 'zélvina', 'orwan', 'maëlis-anh'];
  const cadres = [
    "Mon adresse c'est {a} merci.",
    'Écrivez à {a}',
    'Voici le mail {a} pour le dossier.',
    "Elle m'a donné {a} hier.",
  ];
  const formes = [
    '{p} point {n} arrobase {d} point {e}',
    '{p} point {n} a robase {d} point {e}',
    '{p} tiret {n} arobase {d} point {e}',
    '{p} tiret du bas {n} arobase {d} point {e}',
    '{p}, point, {n}, arobase, {d}, point, {e}',
  ];

  test('cinq graphies : rien de lisible', () async {
    for (final forme in formes) {
      for (var i = 0; i < 160; i++) {
        var nom = patronymes[i % patronymes.length];
        var prenom = prenoms[i % prenoms.length];
        if (i % 4 >= 2) {
          nom = nom[0].toUpperCase() + nom.substring(1);
          prenom = prenom[0].toUpperCase() + prenom.substring(1);
        }
        final domaine = ['example', 'exemple-sante', 'zanmail'][i % 3];
        final ext = ['fr', 'com', 'org'][(i ~/ 3) % 3];
        final adresse = forme
            .replaceFirst('{p}', prenom)
            .replaceFirst('{n}', nom)
            .replaceFirst('{d}', domaine)
            .replaceFirst('{e}', ext);
        final sortie = await redige(cadres[i % 4].replaceFirst('{a}', adresse));
        for (final secret in [prenom, nom, domaine]) {
          expect(sortie, isNot(contains(secret)), reason: adresse);
        }
      }
    }
  });

  // Écrits avant la règle : de la prose à virgules, « tiret » et « arobase ».
  const temoins = [
    'Ajouter un tiret avant arobase dans la consigne.',
    'La touche tiret et la touche arobase sont usées.',
    'Point, tiret, arobase : revoir le clavier lundi.',
    'Il confond tiret, tiret du bas et arobase.',
    'Faire le point, puis arobase, puis le reste.',
    'Au point, arobase, rien à signaler.',
    'Le tiret du bas arobase se tape avec AltGr.',
    'Mettre un tiret, pas un point, avant arobase.',
    'Sur ce point, arobase est obligatoire.',
    'À ce point, a robase ne veut rien dire.',
    'Le robinet fuit, a robase inconnue sur le bon.',
    'Il a robuste santé, point à revoir demain.',
    'Elle a, robe bleue, fait le point ce matin.',
    'Arrobase est une autre graphie du signe.',
    'Écrire arrobase avec deux r dans le manuel.',
    'Un tiret, un point, une virgule : la dictée.',
    'Taper tiret puis arobase puis point puis fr.',
    'Le signe arobase, après le tiret, reste illisible.',
    'Bilan, point, arobase, rien, point, final.',
    'Point sur les messages, arobase, liste, point, clos.',
    'La réunion, point qualité, arobase en panne.',
    'Vernois signale un tiret manquant et arobase.',
    'On note, point, la suite, arobase, à voir.',
    'Le tiret du bas manque, arobase aussi.',
    'Clavier neuf : tiret, arobase, dièse.',
    'Faire un trait, tiret, sous arobase.',
    'Chercher la touche tiret près de arobase.',
    'Elle dicte virgule, point, arobase au hasard.',
    'Point positif, arobase revenu, merci à tous.',
    'Le poste 3 affiche arobase, puis un tiret.',
    'Sans tiret ni arobase, le champ reste vide.',
    'Rappeler le point, l’arobase et le tiret.',
    'Le résident dit arobase, sourit, et repart.',
    'Deux-points, tiret, arobase : touches réparées.',
    'Point à date : arrobase corrigé, tiret aussi.',
    'Il faut un tiret, sinon arobase refuse.',
    'Mise au point, a robase, ordre mal recopié.',
    'La dictée finit par un point, pas par arobase.',
    'Après le tiret, arobase disparaît de l’écran.',
    'Signes à revoir : tiret bas, arobase, esperluette.',
  ];

  test('témoins de prose : au plus 10 % de phrases masquées', () async {
    expect(temoins.toSet().length, greaterThanOrEqualTo(40));
    var masques = 0;
    for (final t in temoins) {
      if ((await Ecluse.redact(t)).mapping.isNotEmpty) masques++;
    }
    // ignore: avoid_print
    print('témoins masqués : $masques / ${temoins.length}');
    expect(masques * 10, lessThanOrEqualTo(temoins.length));
  });

  // Deux adresses qui se suivent (forme de la sonde de #1483).
  test('deux adresses qui se suivent : la seconde reste masquée', () async {
    final sortie = await redige(
        'Écrivez à paul point roux arobase orange fr point Allard point bo '
        'arobase exemple point com.');
    expect(sortie, isNot(contains('Allard')));
    expect(sortie, isNot(contains('exemple')));
  });
}

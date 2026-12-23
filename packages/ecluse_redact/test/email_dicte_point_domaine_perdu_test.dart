import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-955 : e-mail dicté dont le point du domaine est perdu (« zanmin point
/// marquin arobase example fr »). Données synthétiques.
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

  test('point du domaine perdu : rien de lisible', () async {
    for (var i = 0; i < 160; i++) {
      var nom = patronymes[i % patronymes.length];
      var prenom = prenoms[i % prenoms.length];
      if (i % 4 >= 2) {
        nom = nom[0].toUpperCase() + nom.substring(1);
        prenom = prenom[0].toUpperCase() + prenom.substring(1);
      }
      final domaine = ['example', 'exemple-sante', 'zanmail'][i % 3];
      final ext = ['fr', 'com', 'org'][(i ~/ 3) % 3];
      final adresse = '$prenom point $nom arobase $domaine $ext';
      final sortie = await redige(cadres[i % 4].replaceFirst('{a}', adresse));
      for (final secret in [prenom, nom, domaine]) {
        expect(sortie, isNot(contains(secret)), reason: adresse);
      }
    }
  });

  // Écrits avant la règle : de la prose qui porte « point » puis « arobase ».
  const temoins = [
    'Faire le point sur arobase com du clavier.',
    'Un point sur arobase et le reste demain.',
    'Il manque un point et arobase dans la consigne.',
    'Le point avec arobase reste à voir.',
    'Au point, taper arobase puis com.',
    'Mettre un point puis arobase orange fr ensuite.',
    'Point sur les mails : arobase obligatoire, fr aussi.',
    'Le point est que arobase ne marche pas.',
    'Ajouter un point après arobase zanmail fr.',
    'Sans point ni arobase, le champ fr est vide.',
    'Il confond point et arobase sur la version fr.',
    'Faire un point sur la touche arobase com.',
    'Mettre le point avant arobase ou après fr.',
    'Réunion point qualité, arobase en panne.',
    'Point hebdo avec Vernois : arobase à corriger.',
    'On fera le point lundi, arobase compris.',
    'Le point dur reste arobase sur le poste fr.',
    'Point de vigilance sur arobase dans la base com.',
    'Elle tape point, arobase puis fr au hasard.',
    'Il dit point alors que arobase suffit.',
    'Arrivé au point d’accueil, arobase affiché.',
    'Le mail contient un point avant le arobase.',
    'Un point rouge près de arobase sur la touche fr.',
    'Bilan au point mort, arobase illisible.',
    'Faire le point puis envoyer le document fr.',
    'La clé arobase et le point sont usés.',
    'Point positif : plus de erreur arobase.',
    'Ni point ni virgule autour de arobase ici.',
    'À ce point, arobase ou com, peu importe.',
    'Vérifier point par point arobase compris.',
    'Le point noir est arobase qui saute.',
    'Mise au point faite, arobase remis en service.',
    'Le point relais transmet, arobase inutile.',
    'On note le point et on ignore arobase.',
    'Expliquer le point et arobase aux résidents.',
    'Chaque point compte, arobase compris, en fr.',
    'Il a mis un point sous arobase par erreur.',
    'Le second point parle de arobase net.',
    'Point suivant : arobase et accès au net.',
    'Du point de vue technique arobase est net.',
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

  // Sonde de #1483 : deux adresses reliées par un « point » dicté.
  test('deux adresses qui se suivent : la seconde reste masquée', () async {
    final sortie = await redige(
        'Écrivez à paul point roux arobase orange fr point Allard arobase '
        'exemple point com.');
    expect(sortie, isNot(contains('Allard')));
    expect(sortie, isNot(contains('exemple')));
  });
}

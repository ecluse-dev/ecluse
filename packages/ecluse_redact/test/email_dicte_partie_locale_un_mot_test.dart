import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-954 : e-mail dicté dont la partie locale tient en un mot (« zanmin
/// arobase example point fr »). Données synthétiques.
void main() {
  Future<String> redige(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  const patronymes = [
    'marquin', 'belozeau', 'korarand', 'vauvic', 'trerot', 'gaulle2', //
    'plozeau', 'zanmin', 'querivic', 'brinaquin',
  ];
  const prenoms = ['marie', 'julien', 'zélvina', 'orwan', 'maëlis-anh'];
  const cadres = [
    "Mon adresse c'est {a} merci.",
    'Écrivez à {a}',
    'Voici le mail {a} pour le dossier.',
    "Elle m'a donné {a} hier.",
  ];

  test('partie locale d’un seul mot ou collée : rien de lisible', () async {
    for (var i = 0; i < 160; i++) {
      final nom = patronymes[i % patronymes.length];
      final prenom = prenoms[i % prenoms.length];
      var local = i.isEven ? nom : '$prenom$nom';
      if (i % 4 >= 2) local = local[0].toUpperCase() + local.substring(1);
      final domaine = ['example', 'exemple-sante', 'zanmail'][i % 3];
      final ext = ['fr', 'com', 'org'][(i ~/ 3) % 3];
      final adresse = '$local arobase $domaine point $ext';
      final sortie = await redige(cadres[i % 4].replaceFirst('{a}', adresse));
      expect(sortie, isNot(contains(local)), reason: adresse);
      expect(sortie, isNot(contains(domaine)), reason: adresse);
    }
  });

  // Écrits avant la règle : de la prose qui parle d'adresses sans en donner.
  const temoins = [
    'Il faut taper arobase puis orange point fr.',
    'Tapez arobase gmail point com pour finir.',
    'La touche arobase sert avant le nom du site, puis point fr.',
    'Ajoutez le signe arobase devant exemple point org.',
    'Le symbole arobase précède toujours le domaine et point fr.',
    "Après l'arobase, écrire le nom de l'hôpital point fr.",
    'On met arobase wanadoo point fr à la fin.',
    'Chaque adresse du service finit par arobase zanmail point fr.',
    'Toutes les adresses se terminent en arobase example point org.',
    'Remplacer arobase example point fr par le nouveau domaine.',
    'Il manque arobase orange point fr dans le formulaire.',
    'Saisissez arobase puis le fournisseur point com.',
    'Le caractère arobase example point fr ne s’affiche pas.',
    'Vérifier que arobase zanmail point net est bien écrit.',
    'Je dicte arobase exemple-sante point fr pour tout le monde.',
    'Mettre un arobase entre les deux, sans point final.',
    'La touche arobase ne marche plus, faire le point lundi.',
    "Taper arobase avec AltGr puis faire le point sur l'écran.",
    'Le signe arobase est à côté du zéro, pas du point.',
    'Point sur les adresses : arobase obligatoire, extension fr.',
    'On écrit arobase puis le domaine puis point puis fr.',
    'Il a oublié arobase et le point dans son message.',
    'Une adresse sans arobase ni point fr est refusée.',
    'Le logiciel refuse arobase example point fr sans rien devant.',
    'Commencer par le prénom, puis arobase, puis le point fr.',
    'Elle cherche la touche arobase sur le clavier du service.',
    'Ils ont ajouté arobase orange point com à la liste.',
    "Nous gardons arobase zanmail point fr pour l'an prochain.",
    'Vous devez saisir arobase example point eu en minuscules.',
    'Sans arobase devant example point fr, rien ne part.',
    'Changer de arobase wanadoo point fr vers un autre.',
    'Ne pas confondre arobase orange point fr et le site.',
    "Le domaine s'écrit après arobase : example point fr.",
    'Pensez à mettre arobase puis zanmail point com.',
    'On remplace le mot arobase par le signe et point par un point.',
    "Noter arobase, le point et l'extension au tableau.",
    'La consigne dit arobase example point fr, pas autre chose.',
    "L'écran affiche arobase zanmail point org en gris.",
    'Ancienne adresse en arobase orange point fr, à oublier.',
    'Il épelle arobase puis example point fr lentement.',
    'Cliquer sur arobase ouvre le menu, le point fr aussi.',
    'Faire le point : arobase reste difficile à taper.',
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
}

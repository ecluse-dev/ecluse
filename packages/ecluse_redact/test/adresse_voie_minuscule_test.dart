import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Voie en minuscules sans code postal (P2-953). Données synthétiques.

/// Vrai si chaque lettre et chiffre de [partie] est masqué dans [texte].
Future<bool> _masque(String texte, String partie) async {
  final r = await Ecluse.redact(texte);
  final d = texte.indexOf(partie);
  for (var i = d; i < d + partie.length; i++) {
    if (texte[i] == ' ') continue;
    if (!r.entities.any((e) => e.start <= i && i < e.end)) return false;
  }
  return true;
}

void main() {
  const types = ['rue', 'chemin', 'impasse', 'avenue', 'boulevard'];
  const noms = [
    'des lilas', 'des écoles', 'des vignes', 'de la gare', 'de la fontaine', //
    "de l'église", 'du moulin', 'des prés', 'de la mairie', 'du stade',
    'des acacias', 'de vesoul', "d'alsace", 'du lavoir', 'des tilleuls',
    'du château', 'de la liberté', 'des cerisiers', 'de la république',
    'des rosiers', 'du bois', 'de la forge', 'des sapins', 'du général leclerc',
    'des vieilles forges', 'du moulin neuf', 'des trois frères',
    'de la croix de pierre', 'du champ de mars', 'du général de gaulle',
    'du maréchal foch', 'des frères lumière', 'de la grande fontaine',
    'du vieux puits', 'de la côte rouge', 'des grands champs',
    'de jean-jaurès', 'de marie curie', 'de la libération', 'des œillets',
  ];
  const tournures = [
    'il habite {}', '{}', 'Domicilié au {} depuis mai.', 'adresse : {}', //
    'Elle vit {}, seule.', 'je passe {} demain', 'Mme Verdot, {}.',
    'retour au domicile, {} à 14 h',
  ];

  test('200 voies en minuscules masquées en entier', () async {
    final enClair = <int>[];
    var i = 0;
    for (final type in types) {
      for (final nom in noms) {
        final a = '${3 + i * 7 % 190} $type $nom';
        final t = tournures[i % tournures.length].replaceFirst('{}', a);
        if (!await _masque(t, a)) enClair.add(i);
        i++;
      }
    }
    expect(i, 200);
    expect(enClair, isEmpty);
  });

  test('témoins numérotés : au plus 10 %', () async {
    // Écrits avant la règle de contexte, qu'ils n'ont pas réglée.
    const temoins = [
      '3 chemin de fer', '2 rue à sens unique', //
      '- 3 rue de la réflexion (atelier)',
      'Séquence 2 : 4 chemin de la mémoire', 'groupe 6 impasse des émotions',
      'livret 3 avenue des savoirs', 'il y a 2 rue de la gare à traverser',
      'on a fait 3 chemin de la forêt', 'encore 1 boulevard de la chance',
      'salle 8 rue des arts', 'défi 5 chemin des sons',
      'niveau 4 impasse du temps', 'bus 12 rue de la mer',
      'compter 1 rue des aînés pour le loto', 'pion 7 chemin de la ferme',
      'carte 9 rue de la chance', 'épisode 2 boulevard du crime',
      'quiz 3 rue des mots', 'lot 2 avenue de la soupe',
      'les 5 rue de la ville', 'classeur 1 chemin du soin',
      'unité 2 rue du parc', 'bâtiment 3 impasse du couloir',
      "j'en ai vu 4 rue de la paix", 'page 12 rue des enfants',
      'total 3 chemin des dames', 'la 2 boulevard de gauche',
      "tour 6 chemin de l'eau", 'chanson 2 rue des bons enfants',
      'pause de 5 rue de la joie', 'dictée 1 chemin des écoliers',
      'clé 4 impasse de la cave', 'film 3 rue des prairies',
      'poste 2 avenue du matin', 'trajet 2 chemin de la rivière',
      'puzzle 3 chemin du château', 'reste 1 rue de la liste',
      'jour 3 chemin de la guérison', 'sac 2 impasse des jouets',
      'fois 3 rue de suite',
    ];
    var masques = 0;
    for (final t in temoins) {
      final r = await Ecluse.redact(t);
      if (r.entities.any((e) => e.type == EntityType.adresse)) masques++;
    }
    print('témoins masqués : $masques / ${temoins.length}');
    expect(masques, lessThanOrEqualTo(temoins.length ~/ 10));
  });

  test('un nom derrière la voie reste appris pour la pièce suivante', () async {
    final dossier = Dossier();
    const un = 'il habite 8 rue de la gare marie dupont';
    final r = await Ecluse.redact(un, dossier: dossier);
    expect(r.maskedText, isNot(contains('dupont')));
    expect(await _masque(un, '8 rue de la gare'), isTrue);
    final deux = await Ecluse.redact('Vu Dupont lundi.', dossier: dossier);
    final sans = Dossier();
    await Ecluse.redact('il habite marie dupont', dossier: sans);
    final temoin = await Ecluse.redact('Vu Dupont lundi.', dossier: sans);
    expect(deux.maskedText.contains('Dupont'),
        temoin.maskedText.contains('Dupont'));
  });

  test('restauration fidèle', () async {
    const t = 'il habite 18 rue des lilas, à côté du parc.';
    final r = await Ecluse.redact(t);
    expect(r.maskedText, 'il habite [ADRESSE_1], à côté du parc.');
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
  });
}

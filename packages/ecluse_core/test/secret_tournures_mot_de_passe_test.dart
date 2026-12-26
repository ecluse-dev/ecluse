// P2-1263 : « le mot de passe c'est X », « MDP temporaire X »,
// « Identifiants : u / X ». Tout est inventé : valeurs tirées avec la
// graine 1263. Les témoins ont été écrits avant la règle.
import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

/// Vingt formes, `V` = le mot de passe.
const formes = [
  'Le mot de passe c’est V',
  "Le mot de passe c'est V, à changer.",
  'mdp c’est V',
  'Le mot de passe, c’est V.',
  'Le mot de passe temporaire c’est V',
  'MDP temporaire V',
  'mdp provisoire V',
  'Mot de passe temporaire V',
  'Mot de passe provisoire V à changer.',
  'Password temporaire V',
  'Mot de passe temporaire est V',
  'Code wifi c’est V',
  'Identifiants : accueil / V',
  'Identifiants de la borne : accueil / V',
  'identifiants = jdupuis/V',
  'Identifiants du logiciel de soins : soignant / V',
  'Identifiant : u.martin / V',
  'Identifiants de connexion : accueil@exemple.org / V',
  'Identifiants et mot de passe : accueil / V',
  'Identifiants : accueil / « V »',
];

/// Quarante phrases sans mot de passe.
const temoins = [
  'Le mot de passe c’est important.',
  'Le mot de passe c’est à changer tous les 90 jours.',
  'Le mot de passe, c’est personnel.',
  'Le mot de passe c’est le même qu’avant.',
  'Le mot de passe c’est 8 caractères au moins.',
  'Le mot de passe temporaire expire dans 3 jours.',
  'Le mot de passe temporaire sera envoyé demain.',
  'Mot de passe provisoire à demander au 112.',
  'MDP temporaire valable 24 h.',
  'Mot de passe temporaire reçu le 12/03/2026.',
  'Un mot de passe temporaire vous est attribué.',
  'MDP provisoire : voir le classeur.',
  'Le mot de passe c’est l’affaire de chacun.',
  'Identifiants : voir classeur.',
  'Identifiants : nom.prenom / date de naissance',
  'Identifiants nationaux : RPPS / ADELI',
  'Identifiants : RPPS/FINESS',
  'Identifiants du dossier : IPP / NDA',
  'Identifiants : 80012345 / 4512873',
  'Identifiants : voir / p.12',
  'Identifiants envoyés le 12/03 / relance le 15/03.',
  'Identifiants : envoyés / 12/03/2026',
  'Identifiants : accueil / 14h30',
  'Identifiants et badges : 12 / 45 distribués.',
  'Identifiants patients : 2 / 3 vérifiés.',
  'Identifiant unique : oui / non',
  'Identifiants à créer pour 4 / 6 agents.',
  'Les identifiants sont rangés, salle 12 / étage 2.',
  'Identifiants : à demander / urgent.',
  'Identifiants perdus : contacter le 4512 / le 4513.',
  'Identité et identifiants : vérifiés / conformes.',
  'Le mot de passe c’est (voir la note) confidentiel.',
  'Mot de passe temporaire : néant.',
  'Password temporaire requis.',
  'Le code wifi c’est affiché à l’entrée.',
  'Identifiants : aucun / aucun',
  'Changement de mot de passe temporaire prévu en S12.',
  'Identifiants reçus : lundi / mardi.',
  'Le mot de passe c’est fait, merci.',
  'Identifiants : https://exemple.org/page2',
];

void main() {
  const detecteur = SecretDetector();

  /// Dix valeurs par forme, toutes avec un chiffre et la plupart un signe.
  List<(String, String)> cas() {
    final hasard = Random(1263);
    const syllabes = ['so', 'lei', 'ra', 'du', 'pin', 'mo', 'ka', 'ti'];
    final liste = <(String, String)>[];
    for (var tour = 0; tour < 10; tour++) {
      for (final forme in formes) {
        final a = syllabes[hasard.nextInt(syllabes.length)];
        final b = syllabes[hasard.nextInt(syllabes.length)];
        var valeur = '${a.toUpperCase()}$b${1000 + hasard.nextInt(9000)}';
        if (hasard.nextBool()) valeur = '$valeur${'!#*%'[hasard.nextInt(4)]}';
        final position = forme.lastIndexOf('V');
        liste.add((forme.replaceRange(position, position + 1, valeur), valeur));
      }
    }
    return liste;
  }

  test('200 tournures : aucun mot de passe en clair', () async {
    final liste = cas();
    expect(liste, hasLength(200));
    final enClair = <String>[];
    for (final (texte, valeur) in liste) {
      final debut = texte.indexOf(valeur);
      final trouves = await detecteur.detect(NormalizedText.identity(texte));
      final masque = trouves.any(
        (e) =>
            e.type == EntityType.secret &&
            e.start <= debut &&
            e.end >= debut + valeur.length,
      );
      if (!masque) enClair.add(texte);
    }
    expect(enClair, isEmpty, reason: '${enClair.length} / 200 en clair');
  });

  test('200 phrases sans mot de passe : aucune masquée', () async {
    final masquees = <String>[];
    for (final avant in ['', 'Vu. ', 'Note : ', 'RAS.\n', '- ']) {
      for (final temoin in temoins) {
        final trouves =
            await detecteur.detect(NormalizedText.identity('$avant$temoin'));
        if (trouves.isNotEmpty) masquees.add('$avant$temoin');
      }
    }
    expect(masquees, isEmpty, reason: '${masquees.length} / 200');
  });

  test('positions : seul le mot de passe est masqué', () async {
    const texte = 'Identifiants : accueil / Solei4512!, merci.';
    final trouves = await detecteur.detect(NormalizedText.identity(texte));
    expect(trouves.single.value, 'Solei4512!');
    expect(trouves.single.start, texte.indexOf('Solei'));
    expect(trouves.single.type, EntityType.secret);
  });
}

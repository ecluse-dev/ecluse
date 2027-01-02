/// P2-1894 : « Vu Dorvik-Le Goff », « Vu Dorvik-d’Arc », une moitié connue.
/// La particule arrêtait la lecture : le nom restait en clair, ou sa fin.
/// Phrases et noms inventés ; les témoins ont été écrits avant la règle.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const connus = [
  'Dorvik', 'Brelard', 'Quorvaux', 'Kelbrun', 'Drouvier', //
  'Vautrelle', 'Salvignon', 'Treboux', 'Charvolin', 'Perruchot', //
];
const autres = ['Zelgof', 'Malorvin', 'Tarvenic', 'Braveld', 'Goff'];
const particules = [
  'Le ', 'La ', 'de ', 'De ', 'd’', "d'", 'du ', 'Du ', //
];

/// Trois places de la particule : devant la seconde moitié, devant la première
/// moitié d'un composé, et en capitales.
String droite(String connu, String p, String autre) => '$connu-$p$autre';
String gauche(String connu, String p, String autre) =>
    '${p[0].toUpperCase()}${p.substring(1)}$autre-$connu';

Future<String> masque(String t, [Dossier? d]) async =>
    (await Ecluse.redact(t, dossier: d)).maskedText;

bool resteEnClair(String sortie, String connu, String autre) {
  final s = sortie.toLowerCase();
  return s.contains(connu.toLowerCase()) || s.contains(autre.toLowerCase());
}

void main() {
  for (final p in particules) {
    for (final forme in ['droite', 'gauche', 'capitales']) {
      test('« $p » $forme : 0 sur 200', () async {
        final fuites = <String>[];
        var essais = 0;
        for (final connu in connus) {
          for (final autre in autres) {
            for (final verbe in ['Vu', 'Appel de']) {
              for (final piece in [1, 2]) {
                essais++;
                var compose = forme == 'gauche'
                    ? gauche(connu, p, autre)
                    : droite(connu, p, autre);
                if (forme == 'capitales') compose = compose.toUpperCase();
                final tete = 'Mme $connu est là.';
                final d = Dossier();
                final String sortie;
                if (piece == 1) {
                  sortie = await masque('$tete $verbe $compose.');
                } else {
                  await masque(tete, d);
                  sortie = await masque('$verbe $compose.', d);
                }
                if (resteEnClair(sortie, connu, autre)) fuites.add(sortie);
              }
            }
          }
        }
        expect(essais, 200);
        expect(fuites, isEmpty);
      });
    }
  }

  test('une moitié apprise d’un nom double : le composé part en entier',
      () async {
    final d = Dossier();
    await masque('M. Dorvik-Kermel dort.', d);
    for (final s in ['Vu Dorvik-Le Goff.', 'Vu Le Goff-Dorvik.']) {
      final sortie = await masque(s, d);
      expect(sortie, isNot(anyOf(contains('Dorvik'), contains('Goff'))),
          reason: sortie);
    }
  });

  test('un mot en minuscules, un jour ou un mot de service restent', () async {
    const suites = [
      'le goff', 'de nuit', 'du matin', 'de garde', 'la veille', //
      'de Lundi', 'Le Matin', 'du Service', 'de Janvier', 'La Nuit', //
    ];
    for (final suite in suites) {
      final sortie = await masque('Mme Dorvik est là. Voir Dorvik-$suite.');
      expect(sortie, contains(suite), reason: sortie);
    }
  });

  test('aucune moitié connue : rien de neuf n’est masqué', () async {
    for (final t in [
      'Voir Avant-de Partir.',
      'Le Porte-Parole est venu.',
      'Vu Sous-Le Bois.',
    ]) {
      expect(await masque(t), t);
    }
  });

  // Trouvé par `compare_aleatoire.sh --dossiers` sur la première version :
  // remplacer une lecture apprise faisait ressortir le nom plus loin.
  test('le dossier apprend toujours ce qu’il apprenait', () async {
    for (final (tete, suite, nom) in const [
      (
        'Lure-de Mme Karim Roussel-Tissot.',
        'Rappeler Roussel-Tissot.',
        'Roussel'
      ),
      ('Docteur K. Allard-le Mme Ferrandou.', 'Ferrandou absent.', 'Ferrandou'),
      (
        'Docteur P. Océane R. De La Tour-BRISEMOTTE Marie.',
        'Rappeler Brisemotte.',
        'Brisemotte'
      ),
    ]) {
      final d = Dossier();
      await masque(tete, d);
      expect(await masque(suite, d), isNot(contains(nom)));
    }
  });

  test('la réponse est restaurée à l’identique', () async {
    const t = 'Mme Dorvik est là. Vu Dorvik-Le Goff et Le Goff-Dorvik.';
    final r = await Ecluse.redact(t);
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
  });
}

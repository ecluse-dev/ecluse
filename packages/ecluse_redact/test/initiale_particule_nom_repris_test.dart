/// P2-1142 (décision 305) : « J. von Hartzen consulte. Hartzen part. » laissait
/// la seconde mention en clair, dans le texte et dans la pièce suivante du
/// dossier. Phrases et noms inventés.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const particules = ['von', 'van', 'da', 'dos', 'Van', 'Von', 'ibn', 'ten'];
const initiales = ['J', 'K', 'M', 'A', 'P'];
const noms = [
  'Hartzen', 'Quorvaux', 'Brumel', 'Drouvier', 'Vautrin', //
];

Future<String> masque(String t, [Dossier? d]) async =>
    (await Ecluse.redact(t, dossier: d)).maskedText;

void main() {
  test('200 noms : seconde mention masquée, texte seul et pièce suivante',
      () async {
    final dansLeTexte = <String>[];
    final ensuite = <String>[];
    var i = 0;
    for (final particule in particules) {
      for (final initiale in initiales) {
        for (final nom in noms) {
          final premiere = '$initiale. $particule $nom consulte.';
          final seconde = switch (i++ % 3) {
            0 => '$nom part.',
            1 => 'Nous reverrons $nom lundi.',
            _ => 'Ce soir, $nom dort.',
          };
          if ((await masque('$premiere $seconde')).contains(nom)) {
            dansLeTexte.add('$premiere $seconde');
          }
          final d = Dossier();
          await masque(premiere, d);
          if ((await masque(seconde, d)).contains(nom)) {
            ensuite.add('$premiere | $seconde');
          }
        }
      }
    }
    expect(i, 200);
    expect(dansLeTexte.length, lessThanOrEqualTo(20),
        reason: dansLeTexte.join('\n'));
    expect(ensuite.length, lessThanOrEqualTo(20), reason: ensuite.join('\n'));
  });

  // Une lettre suivie d'une particule et d'un mot, sans personne : rien n'est
  // repris plus loin.
  test('témoins : un sigle ou un mot courant n’est pas repris', () async {
    for (final (premiere, mot) in [
      ('Appui côté G. DOS Calé.', 'Calé'),
      ('Escarre hanche D. DOS Rougeur.', 'Rougeur'),
      ('Code B. DA SILICE.', 'Silice'),
      ('Zonage A. VAN UTILITAIRE.', 'Utilitaire'),
      ('Choix A. ZE BEST.', 'Best'),
      ('Taux A. DAS IMC.', 'IMC'),
      ('Réf C. DER ARS.', 'ARS'),
      ('Appui fessier G. dos Rougeur.', 'Rougeur'),
    ]) {
      final suite = 'Voir $mot demain.';
      expect((await masque('$premiere $suite')).endsWith(suite), isTrue,
          reason: '$premiere $suite');
      final d = Dossier();
      await masque(premiere, d);
      expect(await masque(suite, d), suite, reason: premiere);
    }
  });

  test('nom en capitales derrière une particule en minuscules : repris',
      () async {
    final m = await masque('Vu J. van QUORVAUX. QUORVAUX sort.');
    expect(m, isNot(contains('QUORVAUX')), reason: m);
  });
}

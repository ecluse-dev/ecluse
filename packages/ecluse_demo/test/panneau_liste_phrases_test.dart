import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:test/test.dart';

/// P2-1897 : chaque phrase du panneau « Personnes du service » sur ce que la
/// liste masque est tenue ici par le moteur, avec la liste lue comme la démo la
/// lit. Noms inventés.
void main() {
  final panneau =
      RegExp(r'<div id="personnes-limite">(.*?)</div>', dotAll: true)
          .firstMatch(File('web/index.html').readAsStringSync())!
          .group(1)!;

  Future<String> masque(String liste, String texte) async {
    final r = await RedactService(ClientSimule()).propose(texte,
        instruction: 'Résume.', connus: PersonnesConnues.lit(liste).connus);
    return r.pret.masque.maskedText;
  }

  Future<void> tenu(String liste, String ecrit, {required bool masquee}) async {
    final sortie = await masque(liste, 'Vu $ecrit ce matin.');
    expect(sortie.contains(ecrit), !masquee, reason: '$liste / $ecrit');
  }

  test('les quatre phrases sont celles-là', () {
    expect([
      for (final m in RegExp(r'<p>(.*?)</p>').allMatches(panneau)) m[1],
    ], [
      'Un nom de la liste est masqué même écrit en minuscules ou en '
          'capitales, avec ou sans ses accents.',
      'S\'il a au moins 6 lettres, il l\'est aussi avec une lettre doublée ou '
          'deux lettres voisines échangées.',
      'La liste ne protège ni une personne qui n\'y est pas, ni un surnom, ni '
          'un nom au pluriel ou avec une lettre oubliée ou remplacée.',
      'Un nom qui est aussi un mot (« Petit ») est masqué partout, même quand '
          'il sert de mot.',
    ]);
  });

  test('minuscules, capitales, accents', () async {
    await tenu('Zorbanec', 'zorbanec', masquee: true);
    await tenu('zorbanec', 'ZORBANEC', masquee: true);
    await tenu('Béranger', 'beranger', masquee: true);
    await tenu('Vorlinet', 'Vorlinét', masquee: true);
    await tenu('Noël', 'noel', masquee: true);
  });

  test('à partir de 6 lettres : lettre doublée ou lettres échangées', () async {
    await tenu('Zorbanec', 'Zorbannec', masquee: true);
    await tenu('Zorbanec', 'zorbnaec', masquee: true);
    await tenu('Martin', 'Matrin', masquee: true);
    // Cinq lettres : non rattrapé.
    await tenu('Dupré', 'Duppré', masquee: false);
    await tenu('Dupré', 'Durpé', masquee: false);
  });

  test('ce que la liste ne protège pas', () async {
    await tenu('Zorbanec', 'Kermarzo', masquee: false);
    await tenu('Vorlinet', 'Vorli', masquee: false);
    await tenu('Zorbanec', 'Zorbanecs', masquee: false);
    await tenu('Zorbanec', 'Zorbanc', masquee: false);
    await tenu('Zorbanec', 'Zorbanek', masquee: false);
  });

  test('un nom qui est aussi un mot est masqué partout', () async {
    expect(await masque('Petit', 'Un petit effort. Petit déjeuner.'),
        isNot(matches(RegExp('petit', caseSensitive: false))));
  });
}

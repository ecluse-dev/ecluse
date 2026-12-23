/// P2-904 : une adresse de courriel coupée par une fin de ligne (texte lu d'un
/// PDF) sortait en clair. Adresses et noms fabriqués, aucune donnée réelle.
library;

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  group('l’adresse coupée est masquée en entier, fin de ligne comprise', () {
    const coupees = {
      'après le point de la partie locale': 'camille.\nmartin@val-brel.org',
      'avant @': 'camille.martin\n@val-brel.org',
      'après @': 'camille.martin@\nval-brel.org',
      'après le trait d’union du domaine': 'camille.martin@val-\nbrel.org',
      'avant le point de l’extension': 'camille.martin@val-brel\n.org',
      'après le point de l’extension': 'camille.martin@val-brel.\norg',
      'dans le nom': 'camille.mar\ntin@val-brel.org',
      'dans le prénom': 'cam\nille.martin@val-brel.org',
      'dans le domaine': 'camille.martin@va\nl-brel.org',
      'dans l’extension': 'camille.martin@val-brel.or\ng',
      'à une lettre de « .com »': 'camille.martin@exemple-soin.co\nm',
      'deux coupures': 'camille.\nmartin@val-\nbrel.org',
      'fin de ligne précédée d’une espace': 'camille.martin@ \nval-brel.org',
      'fin de ligne Windows': 'camille.martin@\r\nval-brel.org',
    };
    for (final MapEntry(key: nom, value: adresse) in coupees.entries) {
      test(nom, () async {
        final texte = 'Écrire à $adresse avant lundi.';
        final r = await Ecluse.redact(texte);
        final e = r.entities.single;
        expect(e.type, EntityType.email);
        expect(texte.substring(e.start, e.end), adresse);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  group('rien n’est recollé à tort', () {
    const temoins = {
      'mot de la ligne au-dessus': 'Voici le service\njean.martin@exemple.fr',
      'fin de phrase': 'Réponse rapide.\njean.martin@exemple.fr',
      'intitulé seul': 'Courriel\njdurand@exemple.fr',
      'prénom en signature': 'Marie\nmarie.petit@exemple.fr',
      'mot avant une boîte générique': 'lundi\ncontact@exemple.fr',
      'phrase après l’adresse': 'jean.martin@exemple.fr.\nMerci pour tout',
      'mot après l’adresse': 'jean.martin@exemple.fr\ndepuis mars',
      '« @ » isolé': 'rendez-vous @\nLure.',
      'identifiant de réseau social': 'suivez-nous\n@ecluse_demo',
      'adresse web après une phrase': 'voir notre site.\nwww.exemple.fr',
      'site puis adresse': 'www.exemple.fr\njean.martin@exemple.fr',
      'fichier puis adresse': 'bilan.pdf\njean.martin@exemple.fr',
      'numéro puis adresse': 'Paris Cedex 06\nhugo.roux@exemple.org',
      'téléphone puis adresse': '03.81.00.00.00\njean.martin@exemple.fr',
      'prénom en fin de phrase': 'Appeler Marie.\njean.martin@exemple.fr',
    };
    for (final MapEntry(key: nom, value: texte) in temoins.entries) {
      test(nom, () {
        for (final e in const EmailDetector().detect(texte)) {
          expect(texte.substring(e.start, e.end), isNot(contains('\n')));
        }
      });
    }
  });

  // Les 44 régressions de la sonde sur la première tête (décision 252) : les
  // intervalles sont ce que `main` masquait ; aucun ne redevient lisible.
  const sonde = <(String, List<(int, int)>)>[
    ('12 rue des Lilas\n.kervadec@exemple.fr', [(0, 16), (18, 37)]),
    ('né le 3 mai 1950\n.kervadec@exemple.fr', [(6, 16), (18, 37)]),
    ('06 39 98 12 34-zorblan.kerva\ndec@exemple.fr', [(0, 14), (29, 43)]),
    ('3 rue des Lilas-zorblan.kerva\ndec@exemple.fr', [(0, 23), (30, 44)]),
    ('06 39 98 12 34-zorblan.kerva\ndec@exemple.fr', [(0, 14), (29, 43)]),
    ('06 39 98 12 34.zorblan.kerva\ndec@exemple.fr', [(0, 14), (29, 43)]),
    ('06 39 98 12 34_zorblan.kerva\ndec@exemple.fr', [(0, 14), (29, 43)]),
    ('06 39 98 12 34+zorblan.kerva\ndec@exemple.fr', [(0, 14), (29, 43)]),
    ('06 39 98 12 34%zorblan.kerva\ndec@exemple.fr', [(0, 14), (29, 43)]),
    ('06 39 98 12 34\n.zorblan.kerva\ndec@exemple.fr', [(0, 14), (30, 44)]),
    ('06 39 98 12 34\n.zorblan.kervadec@exemple.fr', [(0, 14), (16, 43)]),
    ('+33 6 39 98 12 34-zorblan.kerva\ndec@exemple.fr', [(0, 17), (32, 46)]),
    ('+33 6 39 98 12 34.zorblan.kerva\ndec@exemple.fr', [(0, 17), (32, 46)]),
    ('+33 6 39 98 12 34_zorblan.kerva\ndec@exemple.fr', [(0, 17), (32, 46)]),
    ('+33 6 39 98 12 34+zorblan.kerva\ndec@exemple.fr', [(0, 17), (32, 46)]),
    ('+33 6 39 98 12 34%zorblan.kerva\ndec@exemple.fr', [(0, 17), (32, 46)]),
    ('+33 6 39 98 12 34\n.zorblan.kerva\ndec@exemple.fr', [(0, 17), (33, 47)]),
    ('+33 6 39 98 12 34\n.zorblan.kervadec@exemple.fr', [(0, 17), (19, 46)]),
    (
      'FR76 3000 6000 0112 3456 7890 189-zorblan.kerva\ndec@exemple.fr',
      [(0, 33), (48, 62)]
    ),
    (
      'FR76 3000 6000 0112 3456 7890 189.zorblan.kerva\ndec@exemple.fr',
      [(0, 33), (48, 62)]
    ),
    (
      'FR76 3000 6000 0112 3456 7890 189_zorblan.kerva\ndec@exemple.fr',
      [(0, 33), (48, 62)]
    ),
    (
      'FR76 3000 6000 0112 3456 7890 189+zorblan.kerva\ndec@exemple.fr',
      [(0, 33), (48, 62)]
    ),
    (
      'FR76 3000 6000 0112 3456 7890 189%zorblan.kerva\ndec@exemple.fr',
      [(0, 33), (48, 62)]
    ),
    (
      'FR76 3000 6000 0112 3456 7890 189\n.zorblan.kerva\ndec@exemple.fr',
      [(0, 33), (49, 63)]
    ),
    (
      'FR76 3000 6000 0112 3456 7890 189\n.zorblan.kervadec@exemple.fr',
      [(0, 33), (35, 62)]
    ),
    ('12 rue des Lilas-zorblan.kerva\ndec@exemple.fr', [(0, 24), (31, 45)]),
    ('12 rue des Lilas.zorblan.kerva\ndec@exemple.fr', [(0, 16), (31, 45)]),
    ('12 rue des Lilas_zorblan.kerva\ndec@exemple.fr', [(0, 24), (31, 45)]),
    ('12 rue des Lilas+zorblan.kerva\ndec@exemple.fr', [(0, 16), (31, 45)]),
    ('12 rue des Lilas%zorblan.kerva\ndec@exemple.fr', [(0, 16), (31, 45)]),
    ('12 rue des Lilas\n.zorblan.kerva\ndec@exemple.fr', [(0, 16), (32, 46)]),
    ('12 rue des Lilas\n.zorblan.kervadec@exemple.fr', [(0, 16), (18, 45)]),
    (
      '3 bis avenue de la Gare-zorblan.kerva\ndec@exemple.fr',
      [(0, 31), (38, 52)]
    ),
    (
      '3 bis avenue de la Gare.zorblan.kerva\ndec@exemple.fr',
      [(0, 23), (38, 52)]
    ),
    (
      '3 bis avenue de la Gare_zorblan.kerva\ndec@exemple.fr',
      [(0, 31), (38, 52)]
    ),
    (
      '3 bis avenue de la Gare+zorblan.kerva\ndec@exemple.fr',
      [(0, 23), (38, 52)]
    ),
    (
      '3 bis avenue de la Gare%zorblan.kerva\ndec@exemple.fr',
      [(0, 23), (38, 52)]
    ),
    (
      '3 bis avenue de la Gare\n.zorblan.kerva\ndec@exemple.fr',
      [(0, 23), (39, 53)]
    ),
    (
      '3 bis avenue de la Gare\n.zorblan.kervadec@exemple.fr',
      [(0, 23), (25, 52)]
    ),
    (
      'IBAN : FR76 3000 6000 0112 3456 7890 189\n.kervadec@exemple.fr',
      [(7, 40), (42, 61)]
    ),
    (
      'IBAN FR76 3000 6000 0112 3456 7890 189\n.kervadec@exemple.fr',
      [(5, 38), (40, 59)]
    ),
    (
      'RIB FR76 3000 6000 0112 3456 7890 189\n.kervadec@exemple.fr',
      [(4, 37), (39, 58)]
    ),
    (
      'FR76 3000 6000 0112 3456 7890 189\n.kervadec@exemple.fr',
      [(0, 33), (35, 54)]
    ),
    (
      'Paul Durand 12 rue des Lilas\n.durand@exemple.fr',
      [(0, 11), (12, 28), (30, 47)]
    ),
  ];
  test('rien de ce que « main » masquait ne sort en clair (sonde de #1424)',
      () async {
    for (var n = 0; n < sonde.length; n++) {
      final (texte, masques) = sonde[n];
      final r = await Ecluse.redact(texte);
      for (final (debut, fin) in masques) {
        for (var i = debut; i < fin; i++) {
          if (texte[i].trim().isEmpty) continue;
          expect(r.entities.any((e) => e.start <= i && i < e.end), isTrue,
              reason: 'cas $n, position $i');
        }
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    }
  });

  group('une donnée structurée suivie d’une adresse garde son type', () {
    const cas = {
      'IBAN : FR7630006000011234567890189\nzorblan.kervadec@exemple.fr':
          EntityType.iban,
      'Tél. 06.39.98.12.34\nzorblan.kervadec@exemple.fr': EntityType.telephone,
      'id_285032505601212\nzorblan.kervadec@exemple.fr': EntityType.nir,
    };
    for (final MapEntry(key: texte, value: type) in cas.entries) {
      test(type.name, () async {
        final r = await Ecluse.redact(texte);
        expect(r.entities.map((e) => e.type),
            containsAll([type, EntityType.email]));
      });
    }
  });

  test('un nom collé derrière un numéro reste recollé à la suite', () async {
    const texte = '06.39.98.12.34-zorblan.kerva\ndec@exemple.fr';
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, isNot(contains('zorblan')));
  });

  test('après une adresse complète, une ligne « . » n’est pas recollée', () {
    const texte = 'zelvina.kervadec@exemple.com\n.fr';
    for (final e in const EmailDetector().detect(texte)) {
      expect(texte.substring(e.start, e.end), isNot(contains('\n')));
    }
  });

  // P2-944 : la coupure avant le point de la partie locale.
  group('avant le point de la partie locale, l’adresse est masquée', () {
    for (final adresse in const [
      'camille\n.martin@exemple.fr',
      'zorblan\n.kervadec@exemple.fr',
      'Camille\r\n.Martin@exemple.fr',
      'rose\n.kervadec\n@exemple.fr',
    ]) {
      test(adresse.replaceAll(RegExp('[\r\n]+'), '⏎'), () async {
        final texte = 'Écrire à $adresse avant lundi.';
        final r = await Ecluse.redact(texte);
        final e = r.entities.single;
        expect(e.type, EntityType.email);
        expect(texte.substring(e.start, e.end), adresse);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }

    test('un intitulé sur la ligne du dessus reste lisible', () async {
      final r = await Ecluse.redact('Courriel\n.kervadec@exemple.fr');
      expect(r.maskedText, startsWith('Courriel\n'));
    });
  });

  test('beaucoup d’adresses coupées : empans ordonnés, sans chevauchement', () {
    final texte = 'a.b@exem\nple.fr ; c.d@exemple.fr\n' * 500;
    final lues = const EmailDetector().detect(texte);
    expect(lues, hasLength(1000));
    for (var i = 1; i < lues.length; i++) {
      expect(lues[i].start, greaterThanOrEqualTo(lues[i - 1].end));
    }
  });
}

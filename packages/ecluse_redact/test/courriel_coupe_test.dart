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

  test('beaucoup d’adresses coupées : empans ordonnés, sans chevauchement', () {
    final texte = 'a.b@exem\nple.fr ; c.d@exemple.fr\n' * 500;
    final lues = const EmailDetector().detect(texte);
    expect(lues, hasLength(1000));
    for (var i = 1; i < lues.length; i++) {
      expect(lues[i].start, greaterThanOrEqualTo(lues[i - 1].end));
    }
  });
}

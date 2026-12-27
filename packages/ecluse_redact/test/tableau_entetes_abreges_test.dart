import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1296 : en-têtes abrégés (« NOM_PAT ») ou coupés en deux lignes entre
/// guillemets. Sous trois lignes, rien d'autre ne lit la colonne : le
/// patronyme partait en clair à côté d'un prénom masqué. Tout est inventé.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  group('en-têtes abrégés', () {
    for (final (nom, prenom) in const [
      ('NOM_PAT', 'PRE_PAT'),
      ('NOMPAT', 'PRENPAT'),
      ('Nom_Pat', 'Prenom_Pat'),
      ('PAT_NOM', 'PAT_PRENOM'),
    ]) {
      for (final sep in const [';', '\t', ',']) {
        test('$nom${sep == '\t' ? ' ⇥ ' : sep}$prenom, un seul rang', () async {
          final m = await masque([
            [nom, prenom, 'Service'].join(sep),
            ['QUORVAUX', 'Lucie', 'Pharmacie'].join(sep),
          ].join('\n'));
          expect(m, isNot(contains('QUORVAUX')));
          expect(m, isNot(contains('Lucie')));
          expect(m, contains(nom));
        });
      }
    }

    test('« Nom_Produit », « Nom_Fichier », « Nom_Service » inchangés',
        () async {
      const t = 'Nom_Produit;Nom_Fichier;Nom_Service\n'
          'GANTS;NOTE;CUISINE\nMASQUES;LISTE;PHARMACIE';
      expect(await masque(t), t);
    });
  });

  group('cellule d’en-tête sur deux lignes, entre guillemets', () {
    for (final sep in const [';', '\t', ',']) {
      for (final fin in const ['\n', '\r\n']) {
        test(
            'séparateur ${sep == '\t' ? '⇥' : sep}, '
            'fin ${fin == '\n' ? 'LF' : 'CRLF'}', () async {
          final m = await masque([
            ['"Nom du${fin}patient"', '"Prénom du${fin}patient"', 'Service']
                .join(sep),
            ['QUORVAUX', 'Lucie', 'Pharmacie'].join(sep),
            ['VASTEC', 'Hugo', 'Cuisine'].join(sep),
          ].join(fin));
          for (final n in ['QUORVAUX', 'VASTEC', 'Lucie', 'Hugo']) {
            expect(m, isNot(contains(n)));
          }
          // En tabulation, le nom avale la cellule voisine, avec ou sans cette
          // correction (P2-1290, fiche 3).
          if (sep != '\t') {
            expect(m, contains('Pharmacie'));
            expect(m, contains('Cuisine'));
          }
        });
      }
    }

    test('le patronyme appris est masqué plus loin', () async {
      final m = await masque('"Nom du\npatient";Service\n'
          'QUORVAUX;Pharmacie\n\nQUORVAUX est sorti.');
      expect(m, isNot(contains('QUORVAUX')));
    });

    test('un tableau sans colonne de nom reste inchangé', () async {
      const t = '"Libellé du\nproduit";Quantité\nGANTS;12\nMASQUES;40';
      expect(await masque(t), t);
    });

    test('un guillemet seul dans une phrase ne refuse rien', () async {
      const t = 'Écran de 24" reçu, posé.\nLivraison faite, rien à dire.\n'
          'Second écran de 27" attendu, sans date.';
      expect(await masque(t), t);
    });

    // Chaque ligne à cellule coupée ouvrait un bloc relu, qui en ouvrait
    // d'autres : le temps doublait à chaque ligne.
    test('beaucoup de cellules de données coupées : temps borné', () async {
      final t = [
        'Réf;Commentaire',
        for (var i = 0; i < 40; i++) '$i;"reçu le matin,\nposé le soir"',
      ].join('\n');
      expect(await masque(t), t);
    }, timeout: const Timeout(Duration(seconds: 20)));
  });
}

// P2-1391 : quand l'en-tête « Date de naissance » d'un tableau passait à la
// ligne (liste en PDF), aucune date de la colonne n'était lue. Données
// synthétiques ; la première forme est celle qu'`ecluse_ingest` rend d'un PDF
// produit par LibreOffice.
import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/date_naissance_detector.dart';
import 'package:test/test.dart';

void main() {
  const donnees = 'Durand\tClaire\t12/03/1950\t03 81 22 33 44\t12\n'
      'Vauthier\tJean\t04/07/1941\t03 81 55 66 77\t7';
  const entetes = {
    'trois lignes (PDF)': 'Nom\tPrénom\tDate de \t\t\nnaissance\n'
        '\t\t\tTéléphone\tChambre',
    'deux lignes': 'Nom\tPrénom\tDate de\nnaissance\tTéléphone\tChambre',
    'coupé après « Date »':
        'Nom\tPrénom\tDate\nde naissance\tTéléphone\tChambre',
    'barres': 'Nom | Prénom | Date de\nnaissance | Téléphone | Chambre',
  };

  Iterable<String> lues(String texte) => const DateNaissanceDetector()
      .detect(texte)
      .where((e) => e.type == EntityType.dateNaissance)
      .map((e) => e.value);

  for (final cas in entetes.entries) {
    test('en-tête coupé, ${cas.key} : les dates sont lues', () {
      final lignes =
          cas.key == 'barres' ? donnees.replaceAll('\t', ' | ') : donnees;
      expect(lues('Liste\n${cas.value}\n$lignes'),
          containsAll(['12/03/1950', '04/07/1941']));
    });
  }

  test('en-tête coupé, sans colonne de téléphone', () {
    const texte = 'Nom\tPrénom\tDate de\nnaissance\n'
        'Durand\tClaire\t12/03/1950';
    expect(lues(texte), contains('12/03/1950'));
  });

  test('aucune date ne reste en clair après `Ecluse.redact`', () async {
    final r = await Ecluse.redact(
        'Liste\n${entetes['trois lignes (PDF)']}\n$donnees');
    for (final reste in ['1950', '1941', '12/03', '04/07']) {
      expect(r.maskedText, isNot(contains(reste)));
    }
  });

  for (final texte in [
    // Colonne « Date » nue : rien n'annonce une naissance.
    'Nom\tDate\tObjet\nDurand\t12/03/2026\tVisite',
    'Nom\tDate\nDurand\t12/03/2026',
    // « naissance » ailleurs qu'à la ligne suivante, ou dans une phrase.
    'Nom\tDate\nDurand\t12/03/2026\nActe de naissance à fournir\n',
    'Nom\tDate de\nLa naissance est prévue\nDurand\t12/03/2026',
    // Le tableau s'arrête à la ligne vide.
    'Nom\tDate de\nnaissance\n\nRéunion\t12/03/2026',
    // Autre colonne que celle de l'en-tête coupé.
    'Entrée\tDate de\nnaissance\n12/03/2026\tinconnue',
  ]) {
    test('reste lisible : ${texte.replaceAll('\n', r'\n')}', () {
      expect(lues(texte), isEmpty);
    });
  }

  test('beaucoup d’en-têtes coupés sans ligne vide : coût linéaire', () {
    final texte = 'Nom\tDate de\nnaissance\n' * 3000;
    final montre = Stopwatch()..start();
    lues(texte);
    expect(montre.elapsedMilliseconds, lessThan(3000));
  });
}

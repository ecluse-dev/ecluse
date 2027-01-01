// P2-1805 : un second en-tête collé sous un premier tableau, colonnes dans un
// autre ordre, n'était pas relu. Données inventées.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  for (final sep in ['\t', ';', '|']) {
    final nom = sep == '\t' ? 'tabulation' : sep;
    test('colonnes permutées, séparateur « $nom » : rien en clair', () async {
      String l(List<String> c) => c.join(sep);
      final texte = [
        l(['Nom', 'Date de naissance', 'Matricule']),
        l(['Zelgof', '12/03/1950', '482913']),
        l(['Quorvaux', '04/07/1948', '175320']),
        l(['Matricule', 'Nom', 'Date de naissance']),
        l(['639041', 'Talnedon', '22/11/1953']),
        l(['208457', 'Mordrin', '09/01/1961']),
      ].join('\n');
      final r = await Ecluse.redact(texte);
      for (final valeur in [
        'Zelgof', 'Quorvaux', 'Talnedon', 'Mordrin', //
        '12/03/1950', '04/07/1948', '22/11/1953', '09/01/1961',
        '482913', '175320', '639041', '208457',
      ]) {
        expect(r.maskedText, isNot(contains(valeur)), reason: valeur);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  test('un rang qui contient le mot « Nom » ne change pas les colonnes',
      () async {
    const texte = 'Nom;Date de naissance;Matricule\n'
        'Zelgof;12/03/1950;482913\n'
        'Quorvaux;Nom;175320\n'
        'Talnedon;22/11/1953;639041';
    final r = await Ecluse.redact(texte);
    for (final valeur in ['Zelgof', 'Quorvaux', 'Talnedon', '22/11/1953']) {
      expect(r.maskedText, isNot(contains(valeur)), reason: valeur);
    }
  });

  for (final categorie in ['Poste;Nom', 'Site;Nom', 'Type;Nom', 'Nom;DDN']) {
    test('un rang « $categorie » n’enlève aucune colonne', () async {
      final texte = 'Nom;Fonction\n'
          'Zorvor;IDE\n'
          '$categorie\n'
          'Balzuc;ASH\n'
          'Talnedon;AES';
      final r = await Ecluse.redact(texte);
      for (final valeur in ['Zorvor', 'Balzuc', 'Talnedon']) {
        expect(r.maskedText, isNot(contains(valeur)), reason: valeur);
      }
    });
  }

  // Essai du pilote sur #2487 : la cellule lue sous le second en-tête
  // n'apprenait plus le patronyme qu'elle contient.
  for (final cellule in [
    'Vasseur, Paul Allard.',
    'Paul Allard.',
  ]) {
    test('dossier : « $cellule » apprend encore « Allard »', () async {
      final d = Dossier();
      addTearDown(d.fermer);
      final texte = 'Nom\tDate de naissance\tMatricule\n'
          'CARRÉ Jean\t13-11 1936\t123456\n'
          'Date de naissance\tMatricule\tNom\n'
          '12/12-1956\t654321\t$cellule';
      await Ecluse.redact(texte, dossier: d);
      final suite = await Ecluse.redact('Revoir Allard ce matin.', dossier: d);
      expect(suite.maskedText, isNot(contains('Allard')));
    });
  }
}

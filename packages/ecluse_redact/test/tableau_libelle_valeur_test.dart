import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1318 : sous « Salarié | NOM », la première colonne d'un tableau
/// « libellé | valeur » n'est pas une colonne de noms. Noms synthétiques.
void main() {
  Future<String> redige(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  test('les libellés restent lisibles, le nom reste masqué', () async {
    for (final tete in [
      'Salarié',
      'Salariée',
      'Bénéficiaire',
      'Patient',
      'Résident',
      'Nom',
    ]) {
      for (final sep in ['\t', ';']) {
        final texte = [
          '$tete${sep}ZANBRAEC',
          'Matricule${sep}48213',
          'Poste${sep}Aide-soignante',
          'Service${sep}Hébergement',
          'Téléphone${sep}06 39 98 12 34',
          'N° de sécurité sociale${sep}non communiqué',
          'Ancienneté${sep}6 ans',
          'Statut${sep}CDI',
        ].join('\n');
        final sortie = await redige(texte);
        for (final libelle in [
          'Matricule',
          'Poste',
          'Service',
          'Téléphone',
          'N° de sécurité sociale',
          'Ancienneté',
          'Statut',
        ]) {
          expect(sortie, contains('\n$libelle$sep'), reason: texte);
        }
        expect(sortie, isNot(contains('ZANBRAEC')), reason: texte);
      }
    }
  });

  test('un tableau de personnes ne change pas', () async {
    for (final entete in ['Salarié\tPoste', 'Nom\tFonction', 'Nom\tVille']) {
      final sortie =
          await redige('$entete\nPoste\tIDE\nGrade\tIDE\nZanbraec\tIDE');
      expect(sortie, isNot(matches(r'\n(Poste|Grade|Zanbraec)\t')),
          reason: entete);
    }
  });

  // « Poste » est un patronyme : seul, ou à côté d'un nom, il reste masqué.
  test('un seul libellé, ou un autre mot dans la colonne : rien ne change',
      () async {
    for (final texte in [
      'Salarié\tZANBRAEC\nPoste\tIDE\nPoste\tAS',
      'Salarié\tZANBRAEC\nPoste\tIDE\nGrade\t2\nQuorvaux\tAS',
    ]) {
      expect(await redige(texte), isNot(contains('\nPoste\t')), reason: texte);
    }
  });

  test('les libellés ne passent pas au dossier', () async {
    final dossier = Dossier();
    await Ecluse.redact('Salarié\tZANBRAEC\nPoste\tIDE\nMatricule\t48213',
        dossier: dossier);
    final suite = await Ecluse.redact(
        'Il ne faut pas la lever. Le Poste de nuit reste vacant.',
        dossier: dossier);
    expect(suite.maskedText, contains('Poste'));
    dossier.fermer();
  });
}

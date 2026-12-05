import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Initiale entre une civilité et un patronyme (P2-75). « Dr A. Faure a prescrit »
/// donnait « [NOM_1]. Faure a prescrit » : l'initiale était masquée, le patronyme
/// restait en clair (inversion). C'est la forme usuelle des soignants cités
/// (« Dr M. Dupont », « M. J. Dupuis », « Mme M.-C. Roux »).
void main() {
  const masques = {
    'Dr A. Faure a prescrit': 'Faure',
    'Signé : Dr M. Dupont, médecin coordonnateur': 'Dupont',
    'M. J. Dupuis, kiné': 'Dupuis',
    'Mme R. Lefebvre-Garnier': 'Lefebvre',
    'Mme M.-C. Roux': 'Roux',
    'Dr J.-P. Faure': 'Faure',
    'Docteur P. Martin': 'Martin',
    'Pr J.-L. Zxqvlorn': 'Zxqvlorn',
    'Mme A. B. Quenelle': 'Quenelle',
    'Madame C. de la Fontaine': 'Fontaine',
  };
  for (final MapEntry(key: texte, value: reste) in masques.entries) {
    test('patronyme masqué : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(reste)), reason: r.maskedText);
      expect(r.maskedText, contains('[NOM_'), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  test('« Dr A. Faure » puis « Dr Faure » : une seule personne', () async {
    final r =
        await Ecluse.redact('Dr A. Faure a prescrit. Le Dr Faure rappelle.');
    // Même numéro, deux écritures : une variante (P2-400).
    expect(r.maskedText, contains('[NOM_1]'), reason: r.maskedText);
    expect(r.maskedText, contains('[NOM_1.2]'), reason: r.maskedText);
    expect(r.maskedText, isNot(contains('[NOM_2]')), reason: r.maskedText);
    expect(r.mapping.length, 2, reason: r.maskedText);
  });

  const commeAvant = {
    // Initiale seule : comportement d'avant (l'initiale est le nom connu).
    // P2-343 : la civilité de genre est masquée avec le nom ; le titre
    // professionnel (« Dr ») reste en clair.
    'Mme B. a refusé': '[NOM_1]. a refusé',
    'M. J. est venu': '[NOM_1]. est venu',
    'Dr Faure a prescrit': 'Dr [NOM_1] a prescrit',
  };
  for (final MapEntry(key: texte, value: attendu) in commeAvant.entries) {
    test('inchangé : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, attendu);
    });
  }
}

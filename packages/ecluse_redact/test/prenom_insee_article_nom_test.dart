import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// « Prénom LE NOM » (P2-938) : un prénom que seul le fichier de l'INSEE
/// connaît, suivi d'un patronyme à article, laissait tout en clair (200 / 200).
/// Les noms de ce fichier sont inventés.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'restauration inexacte');
    return r.maskedText;
  }

  const textes = {
    'capitales': 'Vu Tymea LE MALVAUX hier.',
    'article féminin': 'Vu Elouan LA QUORNEC hier.',
    'casse de titre': 'Vu Tymea Le Malvaux hier.',
    'article en capitales, nom en titre': 'Vu Tymea LE Malvaux hier.',
    'espaces insécables': 'Vu Tymea\u00A0LE\u00A0MALVAUX hier.',
    'espace fine insécable': 'Vu Tymea\u202FLE\u202FMALVAUX hier.',
    'composé': 'Vu Tymea LE MALVAUX-RIOU hier.',
    'apostrophe typographique': 'Vu Tymea LE MAL’VAUX hier.',
    'début de texte': 'Tymea LE MALVAUX, chambre 3.',
  };
  for (final MapEntry(key: cas, value: texte) in textes.entries) {
    test('masqué : $cas', () async {
      final sortie = await masque(texte);
      expect(sortie.toLowerCase(), isNot(contains('mal')), reason: sortie);
      expect(sortie.toLowerCase(), isNot(contains('quornec')), reason: sortie);
      expect(sortie, isNot(contains('Tymea')), reason: sortie);
    });
  }

  // Depuis P2-1009, un prénom écrit seul au milieu d'une phrase est masqué :
  // ces phrases vérifient que ce qui le suit n'est pas pris pour son nom.
  for (final (texte, suite) in [
    ('Vu Tymea LE CMP hier.', ' LE CMP hier.'),
    ('Vu Tymea LA MDPH hier.', ' LA MDPH hier.'),
    ('Vu Tymea LE SAMSAH hier.', ' LE SAMSAH hier.'),
    ('Vu Tymea LE LUNDI matin.', ' LE LUNDI matin.'),
    ('Vu Tymea LE MATIN.', ' LE MATIN.'),
    ('Vu Tymea LE HAVRE.', ' LE HAVRE.'),
    ('Vu Tymea Le Mans.', ' Le Mans.'),
    ('Vu Tymea la veille.', ' la veille.'),
    ('Vu Tymea LE\nMALVAUX', ' LE\nMALVAUX'),
  ]) {
    test('la suite reste lisible : ${texte.replaceAll('\n', ' / ')}', () async {
      expect(await masque(texte), 'Vu [NOM_1]$suite');
    });
  }

  // Coût de P2-1009 : le prénom une fois masqué, la prolongation d'un nom à
  // particule prend aussi « LA MADELEINE », qui peut être une commune.
  test('prénom suivi de « DE LA » : la suite est masquée avec lui', () async {
    expect(await masque('Vu Tymea DE LA MADELEINE hier.'),
        'Vu [NOM_1] DE [NOM_2] hier.');
  });
}

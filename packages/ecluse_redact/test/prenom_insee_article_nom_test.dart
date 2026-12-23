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

  for (final texte in [
    'Vu Tymea LE CMP hier.',
    'Vu Tymea LA MDPH hier.',
    'Vu Tymea LE SAMSAH hier.',
    'Vu Tymea LE LUNDI matin.',
    'Vu Tymea LE MATIN.',
    'Vu Tymea LE HAVRE.',
    'Vu Tymea Le Mans.',
    'Vu Tymea la veille.',
    'Vu Tymea LE\nMALVAUX',
    'Vu Tymea DE LA MADELEINE hier.',
  ]) {
    test('inchangé : ${texte.replaceAll('\n', ' / ')}', () async {
      final sortie = await masque(texte);
      expect(sortie, contains('Tymea'), reason: sortie);
    });
  }
}

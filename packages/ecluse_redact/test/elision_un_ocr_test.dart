import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-331 (bloquée) : « 1' » lu comme l'élision de « l' » devant une
/// majuscule ou un sigle.
///
/// Mesure de départ : `agent/specs/P2-330.md`. Sur le témoin abîmé, « Ikea »
/// devient « 1kea » et « 14 h » devient « l4 h » : le texte passe en casse de
/// phrase, et « EHPAD le mardi » (après « 1' ») est masqué comme un
/// établissement, alors qu'avec « l'EHPAD » il ne l'est pas.
///
/// État après P2-333 : une capitale collée à « l' », « d' », « qu' » ou
/// « jusqu' » ne fait plus basculer le texte en casse ordinaire
/// (`casseDuTexte`). Un nom en minuscules reste donc masqué avec « l'EHPAD »
/// (test `elision_capitale_casse_test.dart`), et la fuite que redoutait
/// P2-331 est fermée.
///
/// P2-336 : les trois tests du défaut ne sont plus mis de côté. La cause
/// était l'étendue du masquage d'établissement en casse de phrase (« EHPAD le
/// Mardi » lu comme un nom, avec ou sans élision) ; elle est bornée dans
/// `MinusculesRecapitaliseDetector.borneEtablissement`. P2-331 (lire « 1' »
/// comme « l' ») reste bloquée : ces tests passent sans elle. Chemin :
/// `Ecluse.redact`.
///
/// Textes synthétiques, écrits pour ce test.
void main() {
  Future<RedactResult> masque(String t) => Ecluse.redact(t);

  const doc313 = 'Ouvrir les consignes dans 1\'EHPAD le mardi. '
      'Passage à l4 h devant 1kea.';
  test('garde : un nom en minuscules reste masqué avec « 1\'EHPAD »', () async {
    final r = await masque('Rdv avec m. julien chevrier à 1\'EHPAD lundi.');
    expect(r.maskedText, isNot(contains('chevrier')));
    expect(r.warnings.join(), contains('ne portent pas de majuscule'));
  });

  test('« 1\' » devant un nombre ou une minuscule : casse de phrase intacte',
      () async {
    for (final t in [
      'Rdv avec m. julien chevrier, facture de 1\'500 euros.',
      'Rdv avec m. julien chevrier, 1\'000 places.',
      'Rdv avec m. julien chevrier à 1\'ehpad lundi.',
      'Rdv avec m. julien chevrier, code 11\'EHPAD noté.',
    ]) {
      final r = await masque(t);
      expect(r.maskedText, isNot(contains('chevrier')), reason: t);
    }
  });

  test('document 313 de P2-330 : rien n\'est masqué', () async {
    final r = await masque(doc313);
    expect(r.entities, isEmpty);
  });

  test('la seule ligne « …1\'EHPAD le mardi. » : rien n\'est masqué', () async {
    final r = await masque('Ouvrir les consignes dans 1\'EHPAD le mardi.');
    expect(r.entities, isEmpty);
  });

  test('« 14 h » au lieu de « l4 h » : rien n\'est masqué', () async {
    final r = await masque(
        'Ouvrir les consignes dans 1\'EHPAD le mardi. Passage à 14 h devant 1kea.');
    expect(r.entities, isEmpty);
  });
}

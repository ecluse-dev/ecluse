import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/metier_patronyme_detector.dart';
import 'package:test/test.dart';

/// P2-1153 : nom derrière une fonction abrégée (« IDE BENALI »), sur preuve de
/// personne. Noms inventés ou très courants, aucune donnée réelle.
void main() {
  test('sonde de #1752 : postes abrégés et étiquettes restent lisibles',
      () async {
    for (final t in [
      'IDE coordo informée.', 'Voir kiné respi.', 'VOIR IDE COORDO.', //
      'Voir IDE pavillon.', 'Signature AS Visa : OK', 'Signature AS Ref : 12',
      'Signature AS Âge : 84 ans', 'Retour kiné satisfaisant.',
    ]) {
      expect((await Ecluse.redact(t)).maskedText, t);
    }
    for (final t in [
      'ide benali a été informée.', 'IDE BENALI EST INFORMÉE.', //
      'ide benali prévient la famille.',
    ]) {
      expect((await Ecluse.redact(t)).maskedText.toLowerCase(),
          isNot(contains('benali')));
    }
  });

  const detecteur = MetierPatronymeDetector();

  List<String> lus(String texte) => [
        for (final e in detecteur.detect(texte)) e.value,
      ];

  group('nom lu', () {
    const cas = <String, String>{
      'IDE BENALI INFORMÉE DU CHANGEMENT.': 'BENALI',
      'ide benali informée du changement.': 'benali',
      'as brelard prévenue.': 'brelard',
      'AS Brelard prévenue.': 'Brelard',
      'ASH vautrelle en renfort.': 'vautrelle',
      'AMP KELBRUN présent.': 'KELBRUN',
      'aes marvezin absent.': 'marvezin',
      'psy perruchot revient demain.': 'perruchot',
      'KINÉ TREBOUX PASSE DEMAIN.': 'TREBOUX',
      'Vu avec ide quorvaux.': 'quorvaux',
      'Transmis à as roux, à suivre.': 'roux',
      "Relais pris par l'as haddad.": 'haddad',
      'RAS cette nuit. AS Drouvier': 'Drouvier',
      'ide da silva informée.': 'da silva',
      'IDE LE GOFF informée.': 'LE GOFF',
      'ide sophie benali informée.': 'sophie benali',
    };
    for (final MapEntry(key: texte, value: nom) in cas.entries) {
      test(texte, () {
        final e = detecteur.detect(texte).single;
        expect(e.value, nom);
        expect(e.start, texte.indexOf(nom));
        expect(e.end, texte.indexOf(nom) + nom.length);
      });
    }
  });

  group('mot ordinaire laissé', () {
    for (final texte in const [
      'IDE de nuit',
      'ide absente',
      'AS du matin',
      'ide libérale prévenue.',
      'as rasage accepté',
      'tu as mangé',
      'Tu as vu avec la famille.',
      "tu n'as rien signalé",
      'IDE grippe suspectée',
      'kiné respiratoire prévue',
      'Vu avec ide de garde.',
      'as petit déjeuner',
      'ide morphine administrée',
    ]) {
      test(texte, () => expect(lus(texte), isEmpty));
    }
  });

  test('un nom lu ainsi n’est pas appris', () {
    expect(
      MetierPatronymeDetector.lecturesApprenables('ide benali informée.'),
      isEmpty,
    );
  });

  test('redact masque le nom et garde la phrase', () async {
    final r = await Ecluse.redact('as brelard prévenue.');
    expect(r.maskedText, 'as [NOM_1] prévenue.');
  });

  test('le coût croît avec la longueur, pas avec son carré', () {
    int mesure(int n) {
      final texte = 'vu avec ide quorvaux informée. ' * n;
      final chrono = Stopwatch()..start();
      expect(detecteur.detect(texte), hasLength(n));
      return chrono.elapsedMicroseconds;
    }

    mesure(500);
    final petit = mesure(1000);
    final grand = mesure(8000);
    expect(grand, lessThan(petit * 24 + 500000));
  });
}

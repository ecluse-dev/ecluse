import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/introducteur_nom_detector.dart';
import 'package:test/test.dart';

/// P2-1152 : nom écrit derrière un numéro de chambre ou de lit
/// (`agent/specs/P2-1150.md`, forme B). Personnes inventées.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte, dossier: Dossier(regle: RegleNoms.inclusion)))
          .maskedText;

  group('le nom est masqué, trois casses', () {
    const cas = [
      ('Ch 7 Chevalier : selles ce matin.', 'Chevalier'),
      ('Ch. 4 Drouvier agité cette nuit.', 'Drouvier'),
      ('Chambre 15 Quorvaux a chuté à 6 h.', 'Quorvaux'),
      ('ch7 Brelard : pansement refait.', 'Brelard'),
      ('lit 4 Vautrelle : tension basse.', 'Vautrelle'),
      ('112 : Marvezin : température 38,2.', 'Marvezin'),
      ('Ch 21 Le Goff - glycémie à contrôler.', 'Goff'),
      ('Chambre 2 Da Silva, appeler la famille.', 'Silva'),
    ];
    for (final (texte, nom) in cas) {
      for (final (casse, t) in [
        ('ordinaire', texte),
        ('minuscules', texte.toLowerCase()),
        ('capitales', texte.toUpperCase()),
      ]) {
        test('$casse : $texte', () async {
          expect((await masque(t)).toLowerCase(),
              isNot(contains(nom.toLowerCase())));
        });
      }
    }
  });

  group('les mots du soin restent lisibles, trois casses', () {
    const cas = [
      'Ch 7 douche',
      'Ch 12 calme.',
      'Ch 3 libre',
      'Ch 7 : toilette faite',
      'lit 4 ECG à faire',
      'Chambre 7 Fermée pour travaux',
      'ch 9 petit déjeuner pris',
      'lit 2 occupé',
      '112 : déambulateur oublié',
      'Ch 5 RAS',
    ];
    for (final texte in cas) {
      for (final (casse, t) in [
        ('ordinaire', texte),
        ('minuscules', texte.toLowerCase()),
        ('capitales', texte.toUpperCase()),
      ]) {
        test('$casse : $texte', () async {
          expect(await masque(t), t);
        });
      }
    }
  });

  group('empans', () {
    List<String> lus(String texte) => [
          for (final e in const IntroducteurNomDetector().detect(texte))
            texte.substring(e.start, e.end),
        ];

    test('le nom seul, sans le numéro ni la ponctuation', () {
      expect(lus('Ch 7 Chevalier : selles.'), ['Chevalier']);
    });

    test('nom et prénom en un seul empan', () {
      expect(lus('Ch 7 Chevalier Marcel : selles.'), ['Chevalier Marcel']);
      expect(lus('ch 7 marcel chevalier agité'), ['marcel chevalier']);
    });

    test('un numéro décimal ou une heure ne sont pas une chambre', () {
      expect(lus('lit 1,5 Quorvaux'), isEmpty);
      expect(lus('12 : Quorvaux'), isEmpty);
    });
  });

  test('le nom lu derrière un numéro n\'est pas repris par le dossier',
      () async {
    final dossier = Dossier(regle: RegleNoms.inclusion);
    await Ecluse.redact('Ch 7 Sommier qui grince.', dossier: dossier);
    final suite =
        await Ecluse.redact('Le Sommier est changé.', dossier: dossier);
    expect(suite.maskedText, 'Le Sommier est changé.');
  });
}

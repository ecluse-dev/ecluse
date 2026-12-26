import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/introducteur_nom_detector.dart';
import 'package:test/test.dart';

/// P2-1152 : nom écrit derrière un numéro de chambre ou de lit
/// (`agent/specs/P2-1150.md`, forme B). Personnes inventées.
///
/// P2-1177 : le numéro ne suffit plus, il faut un indice ; en minuscules et en
/// capitales le mot doit être un patronyme de l'Insee (d'où des patronymes
/// courants dans les cas à trois casses).
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte, dossier: Dossier(regle: RegleNoms.inclusion)))
          .maskedText;

  group('le nom est masqué, trois casses', () {
    const cas = [
      ('Ch 7 Chevalier : selles ce matin.', 'Chevalier'),
      ('Ch. 4 Lefebvre agité cette nuit.', 'Lefebvre'),
      ('Chambre 15 Moreau a chuté à 6 h.', 'Moreau'),
      ('ch7 Lambert : pansement refait.', 'Lambert'),
      ('lit 4 Dumont, tension basse.', 'Dumont'),
      ('112 : Perrin : température 38,2.', 'Perrin'),
      ('Ch 21 Le Goff - glycémie à contrôler.', 'Goff'),
      ('Chambre 2 Da Silva, appeler la famille.', 'Silva'),
      ('Ch 3 Petit Mottet : selles.', 'Mottet'),
      ('Ch 7 Masson ne mange pas.', 'Masson'),
      ('Ch 7 Garnier.', 'Garnier'),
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

    test('en casse ordinaire, un nom absent de l\'Insee est masqué', () async {
      expect(await masque('Ch 7 Zavrillec : selles.'),
          'Ch 7 [NOM_1] : selles.');
      expect(await masque('Ch 7 Zavrillec\nCh 8 calme'),
          'Ch 7 [NOM_1]\nCh 8 calme');
    });
  });

  group('sans indice, le mot reste lisible', () {
    const cas = [
      'Ch 34 siphon bouché',
      'Ch 7 BMR isolement',
      'Ch 7 pyrexie',
      'Ch 6 chasse d’eau qui fuit',
      'Ch 7 Tél 06 12 34 56 78',
      'Ch 7 DDN : 12/03/1941',
      'Ch 7 IPP 123456',
      'Ch 7 Autonomie : partielle',
      'Ch 7 TA 12/8',
      'Ch 7 Besançon',
      'Ch 7 Besançon Chailluz',
      'ch 7 petite forme',
      'CH 7 GRANDE FATIGUE',
      'Chambre 1 Tarif double',
    ];
    for (final texte in cas) {
      test(texte, () async {
        expect(await masque(texte), isNot(contains('[NOM')));
      });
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
      expect(lus('Ch 7 Petit Mottet : selles.'), ['Petit Mottet']);
    });

    test('un numéro décimal ou une heure ne sont pas une chambre', () {
      expect(lus('lit 1,5 Quorvaux'), isEmpty);
      expect(lus('12 : Quorvaux'), isEmpty);
    });
  });

  test('le nom lu derrière un numéro n\'est pas repris par le dossier',
      () async {
    final dossier = Dossier(regle: RegleNoms.inclusion);
    await Ecluse.redact('Ch 7 Sommier cassé.', dossier: dossier);
    final suite =
        await Ecluse.redact('Le Sommier est changé.', dossier: dossier);
    expect(suite.maskedText, 'Le Sommier est changé.');
  });
}

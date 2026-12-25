import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1145 : « civilité + particule + nom » écrit en minuscules partait en
/// clair (« Mme le quorvaux », « M. de quorvaux », « Mme van quorvaux »).
/// Noms inventés, fabriqués par syllabes.
void main() {
  // Sonde de #1744 : un masque trop long n'apprenait que le dernier mot.
  test('« mme de marie brelin perrot » : « brelin » seul reste repris',
      () async {
    for (final particule in ['le', 'de', 'van', 'van der', 'ben', 'el', 'da']) {
      final d = Dossier();
      final un = await Ecluse.redact(
          'mme $particule marie brelin perrot est là. brelin rappelle.',
          dossier: d);
      expect(un.maskedText, isNot(contains('brelin')), reason: particule);
      final deux = await Ecluse.redact('brelin rappelle mardi.', dossier: d);
      expect(deux.maskedText, isNot(contains('brelin')), reason: particule);
    }
  });

  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  const debuts = ['quor', 'brel', 'drou', 'zav', 'kel', 'mor', 'trib', 'vast'];
  const milieux = ['va', 'mi', 'lo', 'ri', 'du'];
  const fins = ['vaux', 'nec', 'gard', 'lin', 'rec'];
  // 200 noms : 8 × 5 × 5.
  final noms = [
    for (final d in debuts)
      for (final m in milieux)
        for (final f in fins) '$d$m$f',
  ];

  const particules = [
    'le', 'la', 'les', 'de', 'van', 'von', 'van der', //
    'ben', 'da', 'dos', 'di', 'del', 'el',
  ];

  for (final p in particules) {
    test('« Mme $p nom » : 5 % en clair au plus', () async {
      for (final civilite in ['Mme', 'M.', 'vu monsieur']) {
        var enClair = 0;
        for (final nom in noms) {
          if ((await masque('$civilite $p $nom est là.')).contains(nom)) {
            enClair++;
          }
        }
        expect(enClair, lessThanOrEqualTo(noms.length ~/ 20), reason: civilite);
      }
    });
  }

  test('les tournures ordinaires restent lisibles', () async {
    for (final t in [
      'mme de la chambre 12 dort.',
      'le professeur de sport.',
      'le docteur de campagne.',
      'Monsieur de venu ce soir.',
      'Madame le reçu hier.',
      'mme de parti ce matin.',
      'vu madame la directrice ce matin.',
      'm. le maire a appelé.',
      'monsieur le président est absent.',
      'madame la psychologue passe demain.',
      'mme le docteur est passée.',
      'mme le refuse toujours.',
      'monsieur la voit chaque jour.',
      'demander à mme de signer le formulaire.',
      'prévenir m. de venir lundi.',
      'informer mme de la sortie.',
      'informer mme de la modification du traitement.',
      'mme de la tension à contrôler.',
      'mme du déambulateur au lit.',
      'mme des lunettes neuves.',
      'mme le conteste toujours.',
      'mme de patienter un peu.',
      'm. a avisé mme du changement.',
      'mme de retour dans le service.',
      'dr de garde prévenu.',
      'mme de bonne humeur ce soir.',
      'mme du 3e étage sonne.',
      'à 5 m de distance du lit.',
      'mme de nouveau agitée.',
      'mme la fille de la résidente a téléphoné.',
      'mme de nuit à surveiller.',
      'monsieur du couloir nord déambule.',
      'rappeler à mme de prendre ses médicaments.',
    ]) {
      expect(await masque(t), t);
    }
  });

  test('le verbe qui suit le nom reste lisible', () async {
    expect(await masque('mme de marie brelin rappelle mardi.'),
        endsWith(' rappelle mardi.'));
    expect(await masque('m. le julie brelin refuse.'), endsWith(' refuse.'));
  });

  test('le nom est repris et restauré', () async {
    const t = 'mme le brelin est là. brelin rappelle.';
    final r = await Ecluse.redact(t);
    expect(r.maskedText, isNot(contains('brelin')));
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
  });
}

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1324 : « Voyez Julie Quorvaux » partait en `[NOM_1]`, verbe compris.
/// Personnes inventées. Les cinq mots qui sont aussi des noms de l'Insee sont
/// ceux que le mainteneur a accordés (décision 332).
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  const accordes = ['Voyez', 'Voir', 'Bilan', 'Dossier', 'Copie'];
  const absentsInsee = [
    'Revoir', 'Attendre', 'Accompagner', 'Voyons', 'Orienter', 'Entretien', //
    'Visite', 'Reçu', 'Absence', 'Formation', 'Astreinte', 'Signalement',
  ];

  group('le mot de tête reste lisible devant « Prénom Nom »', () {
    for (final mot in [...accordes, ...absentsInsee]) {
      test(mot, () async {
        for (final tete in [mot, mot.toUpperCase()]) {
          for (final avant in ['', 'Bonjour.\n', 'Merci. ', '- ']) {
            final sortie = await masque('$avant$tete Julie Quorvaux demain.');
            expect(sortie, '$avant$tete [NOM_1] demain.');
          }
        }
      });
    }
  });

  group('rien n\'est rogné ailleurs', () {
    const cas = [
      // Patronyme ou second prénom inconnu devant « Prénom Nom ».
      'Quorvaux Julie Zelgof demain.',
      'Martin Julie Quorvaux demain.',
      // Mots de l'Insee sans accord.
      'Depuis Julie Quorvaux demain.',
      'Courrier Julie Quorvaux demain.',
      // Deux mots seulement : le premier peut être le nom.
      'Bilan Julie demain.',
      'Copie Julie.',
      // Un mot ordinaire derrière le prénom, ou une initiale devant le mot.
      'Bilan Julie Ensemble.',
      'J. Bilan Julie Quorvaux passe.',
      // En cours de phrase ou derrière un libellé.
      'La famille Bilan Julie Quorvaux attend.',
      'Nom : Copie Julie Quorvaux',
    ];
    for (final texte in cas) {
      test(texte, () async {
        final sortie = await masque(texte);
        final premier =
            texte.startsWith('La famille') || texte.startsWith('J. ')
                ? 'Bilan'
                : texte.startsWith('Nom :')
                    ? 'Copie'
                    : texte.split(' ').first;
        expect(sortie, isNot(contains(premier)), reason: sortie);
        expect(sortie, isNot(contains('Julie')), reason: sortie);
      });
    }
  });
}

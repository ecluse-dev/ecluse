import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1328 : « AYANT POUR AVOCAT ME QUORVAUX » laissait le nom en clair.
/// « ME » pronom ne doit rien masquer de plus. Données synthétiques.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  group('« ME » titre d’avocat ou de notaire', () {
    const textes = [
      'AYANT POUR AVOCAT ME QUORVAUX.',
      'AYANT POUR AVOCATE ME QUORVAUX.',
      'REPRÉSENTÉ PAR ME QUORVAUX.',
      'PAR ME\u00A0QUORVAUX ET ME ZELGOF.',
      'AVEC ME D’ORVALIN.',
      'ASSISTÉE DE ME QUORVAUX-ZELGOF.',
      'CABINET DE ME QUORVAUX',
      'ÉTUDE DE ME QUORVAUX, NOTAIRE',
      'NOTAIRE : ME QUORVAUX',
      'CONSEIL : ME QUORVAUX',
      'ME QUORVAUX, AVOCAT AU BARREAU DE DOLE',
      'ME QUORVAUX AU BARREAU DE DOLE',
      'Avocat : ME QUORVAUX',
    ];
    for (final texte in textes) {
      test(texte, () async {
        final sortie = await masque(texte);
        for (final nom in ['QUORVAUX', 'ZELGOF', 'ORVALIN']) {
          expect(sortie, isNot(contains(nom)));
        }
      });
    }

    test('le barreau et la qualité restent lisibles', () async {
      expect(await masque('ME QUORVAUX, AVOCAT AU BARREAU DE DOLE'),
          contains('AVOCAT AU BARREAU'));
    });
  });

  test('un mot ordinaire derrière le nom reste lisible', () async {
    final sortie = await masque('AVOCAT ME QUORVAUX CONTRE DEMAIN.');
    expect(sortie, contains('CONTRE DEMAIN.'));
    expect(sortie, isNot(contains('QUORVAUX')));
  });

  group('« ME » pronom ne masque rien', () {
    const textes = [
      'IL ME DIT QUE TOUT VA BIEN.',
      'MERCI DE ME RAPPELER.',
      'MERCI DE ME RAPPELER AVANT 18H.',
      'SON AVOCAT ME DIT QU’IL VIENDRA.',
      'L’AVOCAT ME CONSEILLE D’ATTENDRE.',
      'L’AVOCAT ME DEMANDE LES PIÈCES.',
      'LE NOTAIRE ME RAPPELLE DEMAIN.',
      'LE CONSEIL ME PARAÎT BON.',
      'ME CONTACTER AU PLUS VITE.',
      'VEUILLEZ ME TRANSMETTRE LE DOSSIER.',
      'IL FINIT PAR ME RAPPELER.',
      'LE COURRIER DE ME PRÉVENIR.',
      'IL FINIT PAR ME DIRE.',
    ];
    for (final texte in textes) {
      test(texte, () async => expect(await masque(texte), texte));
    }
  });
}

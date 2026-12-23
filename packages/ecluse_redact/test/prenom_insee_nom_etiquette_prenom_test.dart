import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-939 : « ALLARD ALLERGIES Solène » laissait le patronyme en clair, et
/// « PATIENTE Solène » le prénom rare. Noms synthétiques.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  const etiquettes = [
    'ALLERGIES',
    'Allergies',
    'PATIENTE',
    'Patiente',
    'PATIENT',
    'RÉSIDENT',
    'NOM',
    'PRÉNOM',
    'AGENT',
    'URGENT',
    'MOTIF ADMISSION',
  ];

  for (final etiquette in etiquettes) {
    test('patronyme et prénom masqués, étiquette lisible : $etiquette',
        () async {
      expect(await masque('Vu ALLARD $etiquette Solène ce matin.'),
          'Vu [NOM_1] $etiquette [NOM_2] ce matin.');
    });
  }

  for (final nom in [
    'ALLARD',
    'LE GUIMARD',
    'DE LA VASSEUR',
    'D’ALEMBRAC',
    'ALLARD-GUIMARD',
    'ÉPRÉVAL',
  ]) {
    test('formes du patronyme, espaces insécables : $nom', () async {
      expect(await masque('Vu $nom\u00A0ALLERGIES\u202FFaustine.'),
          'Vu [NOM_1]\u00A0ALLERGIES\u202F[NOM_2].');
    });
  }

  test('civilité : absorbée avec le prénom, rien en clair', () async {
    for (final texte in ['Vu ALLARD MME Solène.', 'MME Solène']) {
      final sortie = await masque(texte);
      expect(sortie, isNot(contains('ALLARD')));
      expect(sortie, isNot(contains('Solène')));
    }
  });

  test('prénom de la liste écrite à la main', () async {
    final sortie = await masque('Vu ALLARD ALLERGIES Marie.');
    expect(sortie, isNot(contains('ALLARD')));
    expect(sortie, isNot(contains('Marie')));
  });

  for (final etiquette in [
    'NOM',
    'PATIENTE',
    'RÉSIDENTE',
    'AGENT',
    'CONTACT',
    'URGENT',
    'SALARIÉ',
    'TUTEUR',
    'INFIRMIÈRE',
  ]) {
    test('étiquette de personne devant un prénom rare : $etiquette', () async {
      expect(await masque('$etiquette Solène'), '$etiquette [NOM_1]');
    });
  }

  test('« CEDEX » devant une civilité reste lisible', () async {
    expect(await masque('Voir CEDEX Mme Nguyen.'), startsWith('Voir CEDEX '));
  });

  for (final phrase in [
    'Le CSE Nancy vote.',
    'La DRH Santé attend.',
    'Le CCAS Paris instruit.',
    'SERVICE Gériatrie fermé.',
    'URGENT Merci de rappeler.',
    'BILAN ALLERGIES Alimentaires à jour.',
    'COMPTE RENDU RÉUNION Octobre.',
    'ALLARD ALLERGIES\nSolène.',
    'SUIVI TRAITEMENT Matin.',
  ]) {
    test('hors règle, laissé tel quel : ${phrase.replaceAll('\n', '⏎')}',
        () async {
      final sortie = await masque(phrase);
      expect(sortie, contains(phrase.split(RegExp(r'[ \n]')).first));
    });
  }
}

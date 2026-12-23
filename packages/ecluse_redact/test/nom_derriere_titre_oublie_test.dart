import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-976 : un nom lu derrière un titre absorbait le mot ou la civilité qui
/// suivait, et le dossier n'en apprenait plus le patronyme : il sortait en
/// clair, seul, dans la pièce suivante. Toutes les phrases sont synthétiques.
void main() {
  Future<void> attendMasqueDansLaPieceSuivante(
      String premiere, List<String> patronymes) async {
    final dossier = Dossier();
    await Ecluse.redact(premiere, dossier: dossier);
    for (final patronyme in patronymes) {
      final suite = await Ecluse.redact('Le traitement de $patronyme est prêt.',
          dossier: dossier);
      expect(suite.maskedText, isNot(contains(patronyme)),
          reason: '$premiere → $patronyme');
    }
  }

  group('« Prof » suivi d\'un mot de plus', () {
    const cas = {
      'Prof. Lucie Durand Matin': ['Durand'],
      'Prof Pierre Le Goff Pierre Allard': ['Allard'],
      'Prof. Nadia Vuillemot la Lucie N’Diaye': ['Vuillemot'],
      'Prof. Jean-Baptiste Allard Bonsoir Océane,.': ['Allard'],
      'Prof. Ousmane Petit CEDEX': ['Petit'],
      'Prof. Camille N\'Diaye Contact Ornans.': ['N\'Diaye'],
    };
    for (final MapEntry(key: phrase, value: noms) in cas.entries) {
      test(phrase, () => attendMasqueDansLaPieceSuivante(phrase, noms));
    }
  });

  group('une civilité suivante n\'est pas avalée', () {
    const cas = {
      'Dr Vasseur\tMme Quenelle': ['Vasseur', 'Quenelle'],
      'Dr Vasseur Mme Quenelle': ['Vasseur', 'Quenelle'],
      'M. Vasseur\tMme Quenelle': ['Vasseur', 'Quenelle'],
      'Prof N’Diaye Mme Roussel-Tissot Mme Durand': [
        'Roussel-Tissot',
        'Durand'
      ],
    };
    for (final MapEntry(key: phrase, value: noms) in cas.entries) {
      test(phrase, () => attendMasqueDansLaPieceSuivante(phrase, noms));
    }
  });

  test('aucun caractère d\'un nom ne reste lisible dans la pièce même',
      () async {
    for (final phrase in const [
      'Prof. Lucie Durand Matin',
      'Dr Vasseur\tMme Quenelle',
      'Mme Ferrandou M. Nadia Allard',
    ]) {
      final r = await Ecluse.redact(phrase);
      for (final nom in const [
        'Lucie',
        'Durand',
        'Vasseur',
        'Quenelle',
        'Ferrandou',
        'Nadia',
        'Allard'
      ]) {
        expect(r.maskedText, isNot(contains(nom)), reason: phrase);
      }
    }
  });
}

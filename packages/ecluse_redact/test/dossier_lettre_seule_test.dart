// P2-1673 : une lettre seule n'est pas un nom à reprendre en minuscules.
// Toutes les personnes sont inventées.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  const amorces = [
    'CR réunion : M. A. souhaite renégocier.',
    'Appel de M. A. à 17h.',
    'Vu Mme A. ce matin.',
  ];

  Future<String> apres(String amorce, String texte) async {
    final dossier = Dossier();
    await Ecluse.redact(amorce, dossier: dossier);
    return (await Ecluse.redact(texte, dossier: dossier)).maskedText;
  }

  for (final amorce in amorces) {
    test('« a » reste lisible après « $amorce »', () async {
      for (final texte in [
        'Il a signé à 9h.',
        'Il y a du monde à voir.',
        'a rappeler ce soir.',
      ]) {
        expect(await apres(amorce, texte), texte);
      }
    });

    test('« A. » reste masqué après « $amorce »', () async {
      final r = await apres(amorce, 'A. revient demain.');
      expect(r, matches(r'^\[NOM_\d+\]\. revient demain\.$'));
    });
  }

  test('« e » de « 2e » reste lisible après « M. E. »', () async {
    const texte = '2e quinzaine, puis le 2e. Repos 1re semaine.';
    expect(await apres('Courrier de M. E. reçu.', texte), texte);
  });

  // Sonde de #2336 : le patronyme derrière une initiale composée.
  for (final texte in [
    'J-Zelgof absent.',
    'J–Zelgof absent.',
    'Vu J-ZELGOF hier.',
    'Présent : J-Quorvaux.',
  ]) {
    test('le composé « $texte » reste masqué en entier', () async {
      final r = await apres('CR réunion : M. J. souhaite renégocier.', texte);
      expect(r, isNot(anyOf(contains('Zelgof'), contains('ZELGOF'))));
      expect(r, isNot(contains('Quorvaux')));
    });
  }

  // Sonde de #2336 : l'initiale écrite en minuscule reste masquée.
  const initiales = {
    'julien a. a appelé.': r'^\[NOM_\d+\] \[NOM_\d+\]\. a appelé\.$',
    'Zelgof, a. est là.': r'^Zelgof, \[NOM_\d+\]\. est là\.$',
    'a. revient demain.': r'^\[NOM_\d+\]\. revient demain\.$',
    'a . revient.': r'^\[NOM_\d+\] \. revient\.$',
    'M. a. est là.': r'^M\. \[NOM_\d+\]\. est là\.$',
    'mme a est là.': r'^mme \[NOM_\d+\] est là\.$',
  };
  for (final MapEntry(key: texte, value: attendu) in initiales.entries) {
    test('l’initiale en minuscule de « $texte » reste masquée', () async {
      expect(await apres(amorces.first, texte), matches(attendu));
    });
  }

  test('l’initiale de la première pièce reste masquée', () async {
    final r = await Ecluse.redact(amorces.first, dossier: Dossier());
    expect(r.maskedText, 'CR réunion : [NOM_1]. souhaite renégocier.');
  });

  test('un patronyme de deux lettres est repris comme avant', () async {
    final r = await apres('Vu M. Ba hier.', 'ba va mieux.');
    expect(r, matches(r'^\[NOM_\d+\] va mieux\.$'));
  });
}

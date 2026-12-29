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
    const texte = '2e quinzaine : repos, 1re semaine e.';
    expect(await apres('Courrier de M. E. reçu.', texte), texte);
  });

  test('l’initiale de la première pièce reste masquée', () async {
    final r = await Ecluse.redact(amorces.first, dossier: Dossier());
    expect(r.maskedText, 'CR réunion : [NOM_1]. souhaite renégocier.');
  });

  test('un patronyme de deux lettres est repris comme avant', () async {
    final r = await apres('Vu M. Ba hier.', 'ba va mieux.');
    expect(r, matches(r'^\[NOM_\d+\] va mieux\.$'));
  });
}

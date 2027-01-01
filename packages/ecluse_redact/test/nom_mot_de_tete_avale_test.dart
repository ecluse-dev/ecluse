import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1748 : « Vu Lucie Talnedon » formait un seul nom, « Vu » compris, et le
/// `Dossier` n'apprenait pas « Talnedon » (mesure P2-1736).
void main() {
  const tetes = [
    'Vu', 'Vue', 'Revu', 'Revue', 'Reçu', 'Reçue', 'Appelé', 'Appelée', //
    'Rdv', 'RDV', 'Patient', 'Patiente',
  ];

  // Patronymes inventés.
  const noms = ['Talnedon', 'Zelgaf', 'Saint-Quorvan'];

  for (final tete in tetes) {
    test('$tete : le patronyme est repris, même texte et pièce suivante',
        () async {
      for (final nom in noms) {
        final r = await Ecluse.redact('$tete Lucie $nom. $nom a mal dormi.');
        expect(r.maskedText, startsWith('$tete [NOM_'));
        expect(r.maskedText, isNot(contains(nom)));

        final d = Dossier();
        final p1 = await Ecluse.redact('$tete Lucie $nom.', dossier: d);
        final p2 = await Ecluse.redact('$nom a mal dormi.', dossier: d);
        d.fermer();
        expect(p1.maskedText, '$tete [NOM_1].');
        expect(p2.maskedText, isNot(contains(nom)));
      }
    });
  }

  // Ces mots sont aussi des patronymes : ils restent masqués quand rien ne dit
  // qu'un autre mot porte le nom.
  for (final (texte, attendu) in const [
    // Un seul mot à côté du prénom.
    ('Vu Lucie.', '[NOM_1].'),
    // Le dernier mot est un prénom : « NOM Prénom Prénom ».
    ('Patient Julie Marie est là.', '[NOM_1] est là.'),
    // Capitales : convention « NOM Prénom ».
    ('VU Julie Talnedon est là.', '[NOM_1] est là.'),
    // Derrière une civilité.
    ('Mme Vu Lucie Talnedon est là.', '[NOM_1] est là.'),
    // Cellules séparées par une tabulation.
    ('Vu\tLucie Talnedon', '[NOM_1]'),
  ]) {
    test('reste masqué en entier : $texte', () async {
      expect((await Ecluse.redact(texte)).maskedText, attendu);
    });
  }
}

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Contrôles du pilote (décision 317). Noms inventés.
void main() {
  // P2-1242 : un nom lu dans un tableau est repris dans la pièce suivante.
  for (final tableau in [
    'Nom;Poste\nMalvaux;IDE',
    'Nom;Poste\nPaul Malvaux;IDE;',
    'Nom\tPrénom\nMalvaux\tPaul',
    'Nom,Chambre\nMALVAUX,12',
    'Patient;Poste\nMalvaux;IDE\nQuorvaux;AS',
  ]) {
    test('repris après : ${tableau.replaceAll('\n', ' / ')}', () async {
      final d = Dossier();
      await Ecluse.redact(tableau, dossier: d);
      for (final t in ['Vu Malvaux ce matin.', 'MALVAUX dort.']) {
        final r = await Ecluse.redact(t, dossier: d);
        expect(r.maskedText.toLowerCase(), isNot(contains('malvaux')),
            reason: t);
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
      }
    });
  }

  test('une colonne d’objets n’apprend rien', () async {
    final d = Dossier();
    await Ecluse.redact('Nom;Quantité\nGants;12', dossier: d);
    const t = 'Gants changés ce matin.';
    expect((await Ecluse.redact(t, dossier: d)).maskedText, t);
  });

  // P2-1225 : deux lignes de rôle qui se suivent valent un formulaire.
  test('deux lignes de rôle : noms masqués', () async {
    final r = await Ecluse.redact('Tuteur : Malvaux\nMédecin : Quorvaux');
    expect(r.maskedText, isNot(contains('Malvaux')));
    expect(r.maskedText, isNot(contains('Quorvaux')));
  });

  test('une seule ligne de rôle reste lisible', () async {
    const t = 'Référent : qualité';
    expect((await Ecluse.redact(t)).maskedText, t);
  });
}

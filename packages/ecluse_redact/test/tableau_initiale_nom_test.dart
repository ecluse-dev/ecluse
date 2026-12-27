import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1399 : « P. Nom » sous un en-tête de rôle, sans colonne « Nom ».
/// Noms inventés.
void main() {
  for (final entete in ['Juriste', 'Avocat', 'Gestionnaire', 'Référent']) {
    for (final (forme, tableau) in [
      (
        'markdown',
        '| Dossier | $entete |\n|---|---|\n| 24-118 | P. Zavrillec |'
      ),
      ('tabulations', 'Dossier\t$entete\n24-118\tP. Zavrillec'),
      ('points-virgules', 'Dossier;$entete\n24-118;P. Zavrillec'),
      ('barres', 'Dossier | $entete\n24-118 | J.-P. de Zavrillec'),
    ]) {
      test('« $entete », $forme : la cellule est masquée', () async {
        final r = await Ecluse.redact(tableau);
        expect(r.maskedText, isNot(contains('Zavrillec')));
        expect(r.maskedText, contains('24-118'));
        expect(r.maskedText, contains(entete));
        expect(Ecluse.restore(r.maskedText, r.mapping), tableau);
      });
    }
  }

  test('une cellule sans initiale, ou un autre en-tête : inchangés', () async {
    for (final t in [
      'Dossier;Juriste\n24-118;Pôle social',
      'Dossier;Juriste\n24-118;En attente',
      'Prélèvement;Germe\n24-118;E. Coli',
      'Dossier;Salle\n24-118;B. Annexe',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, t);
    }
  });
}

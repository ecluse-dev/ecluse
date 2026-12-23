import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Une colonne « Patient » (P2-919) ne doit rien faire oublier au dossier : le
/// nom d'une cellule, masqué dans la pièce 1, l'est encore seul dans la pièce 2
/// (décision 261). Noms fabriqués.
void main() {
  group('dossier : colonne de personnes puis mention seule', () {
    for (final (tableau, mention, nom) in const [
      ('Patient;Ville\nPaul Malvaux;Vesoul', 'Vu Malvaux lundi.', 'Malvaux'),
      ('Patient;Ville\nPaul Quenelle;Vesoul', 'Quenelle lundi.', 'Quenelle'),
      (
        'patient\tAGENT\n338\tvasseur\n04.97 43 69 74\t07 47 35 16 64, Paul Allard.',
        'Allard lundi.',
        'Allard'
      ),
    ]) {
      test(mention, () async {
        final dossier = Dossier();
        final un = await Ecluse.redact(tableau, dossier: dossier);
        final deux = await Ecluse.redact(mention, dossier: dossier);
        expect(un.maskedText, isNot(contains(nom)));
        expect(deux.maskedText, isNot(contains(nom)));
        expect(dossier.restore(un.maskedText), tableau);
        expect(dossier.restore(deux.maskedText), mention);
      });
    }
  });

  // Un nombre dans la cellule d'un prénom levait une StateError (décision 265).
  for (final texte in const [
    'Agent;Poste\nPaul 24;IDE',
    'AGENT;POSTE\nPAUL 24;IDE',
    'Patient,Chambre\nLucie 3,UHR\nPaul 12,UHR',
  ]) {
    test('cellule « prénom nombre » : masquée sans erreur, $texte', () async {
      final dossier = Dossier();
      final r = await Ecluse.redact(texte, dossier: dossier);
      expect(r.maskedText.toLowerCase(), isNot(contains('paul')));
      expect(r.maskedText, isNot(contains('Lucie')));
      expect(dossier.restore(r.maskedText), texte);
    });
  }
}

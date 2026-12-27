import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1411 : « Cordialement, / DEVIS ANNUEL » est un titre, pas une signature.
/// Personnes inventées.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  for (final titre in const [
    'DEVIS ANNUEL',
    'CONTRAT CIVIL',
    'FICHES DOULEUR'
  ]) {
    test('reste lisible : $titre', () async {
      final texte = 'Cordialement,\n\n$titre\n06 12 34 56 78';
      expect(await masque(texte), 'Cordialement,\n\n$titre\n[TELEPHONE_1]');
    });
  }

  for (final nom in const [
    'JULIE MARTIN',
    'PAUL VELZORQUI',
    'CARTE MARC', // un genre de document devant un prénom reste une personne
    'Devis Quorvaux', // hors capitales : inchangé
  ]) {
    test('masqué : $nom', () async {
      final texte = 'Cordialement,\n$nom';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, 'Cordialement,\n[NOM_1]');
      final e = r.entities.single;
      expect(texte.substring(e.start, e.end), nom);
    });
  }
}

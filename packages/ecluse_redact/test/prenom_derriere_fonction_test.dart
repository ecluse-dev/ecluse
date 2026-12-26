import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1199 : en capitales, prénom derrière une fonction du soin. Lignes
/// fabriquées.
void main() {
  Future<String> rendu(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  test('le prénom derrière une fonction est masqué', () async {
    expect(await rendu('LA PSYCHOLOGUE DANIELLE REÇOIT LA FAMILLE.'),
        'LA PSYCHOLOGUE [NOM_1] REÇOIT LA FAMILLE.');
    expect(await rendu("L'ASH ACHILLE A NETTOYÉ LA CHAMBRE."),
        "L'ASH [NOM_1] A NETTOYÉ LA CHAMBRE.");
  });

  test('la position désigne le prénom seul', () async {
    const texte = "RELÈVE FAITE PAR L'INFIRMIER ABDELMAJID.";
    final e = (await Ecluse.redact(texte))
        .entities
        .singleWhere((e) => e.type.name == 'nom');
    expect(texte.substring(e.start, e.end), 'ABDELMAJID');
  });

  test('un mot courant homonyme d\'un prénom reste lisible', () async {
    for (final texte in const [
      "L'INFIRMIÈRE CLAIREMENT DÉBORDÉE.",
      'LA PSYCHOLOGUE ABSENTE CE MATIN.',
      "L'ÉDUCATRICE JOIE ET BONNE HUMEUR.",
    ]) {
      expect(await rendu(texte), texte, reason: texte);
    }
  });

  test('rien n\'est lu sur une ligne en casse ordinaire', () async {
    const texte = 'La psychologue reçoit, AS DANIELLE notée.';
    final entites = (await Ecluse.redact(texte)).entities;
    expect(entites.where((e) => e.value == 'DANIELLE'), isEmpty);
  });
}

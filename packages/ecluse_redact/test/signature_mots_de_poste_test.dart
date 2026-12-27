// P2-1330 (F3 de P2-1326) : « DECT » et « AGENT » sous un prénom ne sont pas
// des patronymes. Ni l'un ni l'autre n'est au fichier INSEE. Noms inventés.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

Future<String> _masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  test('« DECT » devant un numéro et « AGENT DE … » restent lisibles',
      () async {
    for (final (texte, mot) in [
      ('Julie\nDECT 4521', 'DECT 4521'),
      ('Julie\nDECT : 4521', 'DECT : 4521'),
      ('Cordialement\nJulie\nAGENT D\'ACCUEIL', 'AGENT D\'ACCUEIL'),
      ('Julie\nAGENT DE SERVICE HOSPITALIER', 'AGENT DE SERVICE'),
      ('Paul\nAgente administrative', 'Agente administrative'),
    ]) {
      final sortie = await _masque(texte);
      expect(sortie, contains(mot), reason: texte);
      expect(sortie, isNot(contains('Julie')), reason: texte);
      expect(sortie, isNot(contains('Paul')), reason: texte);
    }
  });

  test('le mot reste masqué quand rien ne dit que c\'est un poste', () async {
    for (final texte in [
      'M. AGENT',
      'Mme DECT',
      'M. AGENT DE Vesoul',
      'Nom : DECT',
    ]) {
      final sortie = await _masque(texte);
      expect(sortie, isNot(contains('AGENT')), reason: texte);
      expect(sortie, isNot(contains('DECT')), reason: texte);
    }
  });

  test('le nom voisin reste masqué', () async {
    for (final texte in [
      'Julie Quorvalec\nDECT 4521',
      'Julie\nDECT 4521\nZavrillec Ouandrine',
      'AGENT D\'ACCUEIL\nMme Quorvalec',
    ]) {
      final sortie = await _masque(texte);
      expect(sortie, isNot(contains('Quorvalec')), reason: texte);
      expect(sortie, isNot(contains('Julie')), reason: texte);
    }
  });
}

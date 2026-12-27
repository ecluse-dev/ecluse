import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:test/test.dart';

/// P2-1393 : l'export peut être remis à un DPO. Aucune de ses phrases ne doit
/// être plus rassurante que `LIMITES.md`, ni dater d'avant une capacité livrée
/// (mesure P2-1370). Journal vide : les phrases visées sont des textes fixes.
void main() {
  final x = AuditExporter.agrege(const []);
  final rendus = {
    'aipd markdown': AipdRendu.markdown(x),
    'aipd texte': AipdRendu.texte(x),
    'aipd imprimable': AipdRendu.html(x),
    'rapport DPO': RapportDpo.html(x),
    'résumé DPO': RapportDpo.htmlLisible(x),
  };

  test('aucune phrase relevée par P2-1370 ne revient', () {
    for (final r in rendus.entries) {
      final t = r.value.replaceAll('&#39;', '\'');
      for (final phrase in [
        'IBAN non français',
        'IBAN étrangers',
        'IBAN français',
        'jamais lu à moitié',
        'La restauration est exacte',
        'ne servent pas dans un autre',
      ]) {
        expect(t, isNot(contains(phrase)), reason: '${r.key} : $phrase');
      }
    }
  });

  test('les limites que l\'export taisait figurent dans « Limites connues »',
      () {
    final t = AipdRendu.markdown(x);
    final limites = t.substring(t.indexOf('## Limites connues'));
    for (final extrait in [
      'nom de famille seul, sans civilité',
      'PDF abîmé peut perdre une page sans avertissement',
      'maladie rare qu\'Écluse ne rattache pas à une personne',
      'dictée en toutes lettres',
      'contenus masqués et les commentaires',
    ]) {
      expect(limites, contains(extrait));
    }
  });

  test('version des textes', () {
    expect(versionTextesAipd, 3);
    expect(versionTextesDpo, 6);
  });
}

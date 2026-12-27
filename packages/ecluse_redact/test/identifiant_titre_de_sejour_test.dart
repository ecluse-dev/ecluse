import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1409 : le numéro d'un titre ou d'une carte de séjour derrière son
/// étiquette. Valeurs inventées ; le format (dix chiffres, ou deux lettres et
/// sept chiffres) est supposé.
void main() {
  Future<RedactResult> lire(String texte) => Ecluse.redact(texte);

  for (final etiquette in [
    'Titre de séjour',
    'Carte de séjour',
    'TITRE DE SÉJOUR',
    'carte de sejour',
    'Titre\u00A0de\u00A0séjour',
  ]) {
    for (final valeur in ['8041275963', 'VS4127596', '80 41 27 59 63']) {
      for (final liaison in [' : ', ' ', ' n° ', ' est le ']) {
        final texte = '$etiquette$liaison$valeur.';
        test('masqué et restauré : $texte', () async {
          final r = await lire(texte);
          expect(r.maskedText, isNot(contains(valeur.substring(2))));
          expect(r.entities.single.type, EntityType.pieceIdentite);
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        });
      }
    }
  }

  for (final temoin in [
    'Titre de séjour : à renouveler en mars 2027',
    'Titre de séjour 2025-2026',
    'Carte de séjour valable 10 ans, déposée le 12/03/2026.',
    'Titre de séjour : 225 € de taxe',
    'Une carte de séjour, 3 pièces à fournir',
    'Titre de séjour : dossier 12',
  ]) {
    test('lisible : $temoin', () async {
      expect((await lire(temoin)).maskedText, temoin);
    });
  }
}

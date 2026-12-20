import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-823 (famille `cp_sous_ligne` de `agent/specs/P2-793.md`) : un code
/// postal seul sur sa ligne est masqué quand la ligne d'avant est une boîte
/// postale, un complément d'adresse, une date de naissance, un libellé
/// d'adresse ou un établissement que le détecteur d'établissements ne
/// retient pas en entier (commune au bout, capitales). Textes synthétiques ;
/// chemin mesuré : `Ecluse.redact`.
void main() {
  Future<RedactResult> masque(String t) => Ecluse.redact(t);

  final masques = <String>[
    'BP 42\n25290',
    'BP 42\n\n25290',
    'B.P. 7\n25290\nMerci de confirmer la réception.',
    'Bâtiment B\n25290',
    'BÂTIMENT B\n25290',
    'Résidence des Tilleuls\n25290',
    'Le Bourg\n25290',
    'ZA des Prés\n25290',
    'Lieu-dit Les Fins\n25290',
    'Appartement 12\n25290',
    'Né le 12/03/1950\n25290',
    'Née le 12/03/1950\n25290\n',
    'Adresse :\n25290',
    'ADRESSE :\n25290',
    'Domicile :\n25290',
    'Courrier :\n25290',
    'Coordonnées :\n25290',
    'Suivi :\n25290',
    'Centre hospitalier de Vesoul\n25290',
    'CENTRE HOSPITALIER DE VESOUL\n25290',
    'RÉSIDENCE LES CHARMILLES\n25290',
    'FOYER LES GLYCINES\n25290\r\n',
    'Foyer Les Glycines\r\n25290\r\nRendez-vous à prévoir.',
  ];
  for (final texte in masques) {
    test('masqué : ${texte.replaceAll('\n', '⏎').replaceAll('\r', '␍')}',
        () async {
      final r = await masque(texte);
      expect(r.maskedText, isNot(contains('25290')));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      expect(
          r.entities.where((e) => e.type == EntityType.adresse), hasLength(1));
    });
  }

  group('inchangé : la ligne d\'avant n\'annonce pas une adresse', () {
    for (final texte in [
      'Score final :\n25290',
      'Numéro de suivi :\n25290',
      'Total\n25290',
      'Quantité commandée\n25290\nPièces.',
      'Lot 12\n25290',
      'Référence BP 42 du dossier\n25290',
      'Le score était de\n25290',
      'Résidence principale du patient, voir le dossier médical complet ici.\n25290',
      'Né le 12/03/1950 à Besançon\n25290',
    ]) {
      test(texte.replaceAll('\n', '⏎'), () async {
        final r = await masque(texte);
        expect(r.maskedText, contains('25290'));
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
    test('un code postal sans département n\'est pas masqué', () async {
      final r = await masque('BP 42\n00000');
      expect(r.maskedText, contains('00000'));
    });
    test('nombre à cinq chiffres suivi d\'un mot : règle d\'avant', () async {
      final r = await masque('Bâtiment B\n25290\nBon');
      expect(Ecluse.restore(r.maskedText, r.mapping), 'Bâtiment B\n25290\nBon');
    });
  });
}

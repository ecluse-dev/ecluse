import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-654 : un texte d'utilisateur qui ressemble à un jeton déformé
/// (`[NOM-1]`, `[NOM:1]`, `[NOM#1]`, `[NOM_1` sans crochet fermant) est
/// neutralisé comme `[NOM_1]` l'est déjà : aller-retour identique, sans signal
/// de restauration (témoins de la sonde de #1053).
const _temoins = [
  'Ticket [INS-1] ouvert.',
  'Gabarit : [NOM-1] [PRENOM-1]',
  'Champ [TELEPHONE:1] du formulaire',
  'Clé [SECRET#1] tournée',
  'Étiquette [RESEAU-2] posée',
  '[IBAN:1] à remplir',
  'Code [SIREN-3] du modèle',
  'Variable [EMAIL#2]',
  '[NOM_1 du gabarit',
  'Modèle [ADRESSE_2 à compléter',
  'Balise [IDENTIFIANT-4]',
  'Colonne [VEHICULE:1]',
  'Voir [NOM-12] et [NOM:3.4]',
  'Code [INS-2024]',
  '[NOM-1] [NOM_1] [NOM_1',
  'Champ [TELEPHONE_1 du formulaire',
];

void main() {
  for (final t in _temoins) {
    test('aller-retour sans signal : « $t »', () async {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, isNot(contains('[NOM-')), reason: r.maskedText);
      final (texte, signaux) = Ecluse.restoreAvecRapport(
        r.maskedText,
        r.mapping,
      );
      expect(texte, t);
      expect(signaux, isEmpty);
    });
  }

  test(
    'mêlé à une vraie donnée : la donnée reste masquée, aller-retour exact',
    () async {
      for (final t in [
        'Mme Lucienne Parmentier, gabarit [NOM-1].',
        '[NOM-1] : Lucienne Parmentier',
        'Tél 06 99 00 11 22 [TELEPHONE:1]',
        'M. Anselme Grivot [NOM_1 du gabarit',
        'Lucienne Parmentier\n[NOM#2]',
        '25000 Besançon [ADRESSE-1]',
      ]) {
        final r = await Ecluse.redact(t);
        expect(r.maskedText, isNot(contains('Parmentier')), reason: t);
        expect(r.maskedText, isNot(contains('Grivot')), reason: t);
        expect(r.maskedText, isNot(contains('06 99')), reason: t);
        final (texte, signaux) = Ecluse.restoreAvecRapport(
          r.maskedText,
          r.mapping,
        );
        expect(texte, t);
        expect(signaux, isEmpty, reason: t);
      }
    },
  );

  test('un libellé qu\'Écluse n\'émet pas n\'est pas touché', () async {
    for (final t in ['[A-1] puis [Note-1] et [voir:2]', 'Étape 1-2, NOM-1']) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, t);
      expect(r.warnings, isEmpty);
    }
  });

  test('un vrai jeton déformé par le LLM reste signalé', () {
    final (_, signaux) = Ecluse.restoreAvecRapport(
      'Bonjour [NOM-1]',
      TableDeCorrespondance.depuis(const {}),
    );
    expect(signaux, isNotEmpty);
  });
}

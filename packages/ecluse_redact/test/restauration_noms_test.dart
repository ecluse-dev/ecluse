import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Relecture d'octobre 2026 (P1-26), reprise par P2-400 : la restauration est
/// exacte (chaque écriture d'un nom a son jeton, `[NOM_1]`, `[NOM_1.2]`),
/// plus d'harmonisation sur la forme la plus complète ; deux personnes de
/// sexes différents ne sont pas fusionnées sur un patronyme commun.
void main() {
  Future<(RedactResult, String)> aller(String texte) async {
    final r = await Ecluse.redact(texte);
    return (r, Ecluse.restore(r.maskedText, r.mapping));
  }

  group('une valeur par jeton, restauration exacte (P2-400)', () {
    test('patronyme seul puis titre + prénom + nom', () async {
      const texte = 'Costa arrive. Dr Nadia Costa part. Nadia Costa revient.';
      final (r, restaure) = await aller(texte);
      // Trois écritures, un seul numéro : « Nadia Costa » (hors titre) est la
      // même surface aux deux dernières mentions.
      expect(
          r.mapping.entrees.map((e) => e.$2).toSet(), {'Costa', 'Nadia Costa'});
      expect(r.mapping.jetons.every((j) => j.startsWith('[NOM_1')), isTrue);
      expect(restaure, texte);
    });

    test('titre + patronyme puis titre + prénom + nom', () async {
      const texte = 'Dr Costa arrive. Plus tard Dr Nadia Costa part.';
      final (r, restaure) = await aller(texte);
      expect(
          r.mapping.entrees.map((e) => e.$2).toSet(), {'Costa', 'Nadia Costa'});
      expect(restaure, texte);
    });

    test('mention complète en premier : une variante pour la courte', () async {
      const texte = 'Mme Alice Martin est là. Mme Martin part.';
      final (r, restaure) = await aller(texte);
      expect(r.mapping.entrees.map((e) => e.$2).toSet(),
          {'Mme Alice Martin', 'Mme Martin'});
      expect(restaure, texte);
    });
  });

  group('deux personnes de sexes différents, même patronyme', () {
    test('M. Jean Dupont et Mme Dupont : deux jetons, aller-retour exact',
        () async {
      const texte = 'M. Jean Dupont et son épouse Mme Dupont.';
      final (r, restaure) = await aller(texte);
      expect(r.mapping.length, 2);
      expect(restaure, texte);
    });

    test('Mme Dupont puis M. Pierre Dupont : deux jetons', () async {
      const texte = 'Mme Dupont est venue. M. Pierre Dupont aussi.';
      final (r, restaure) = await aller(texte);
      expect(r.mapping.length, 2);
      expect(restaure, texte);
    });

    test('même sexe, même patronyme : toujours le même numéro', () async {
      const texte = 'M. Jean Dupont est là. M. Dupont part.';
      final (r, restaure) = await aller(texte);
      expect(r.maskedText, '[NOM_1] est là. [NOM_1.2] part.');
      expect(restaure, texte);
    });

    test('sans civilité : même numéro, une variante', () async {
      const texte = 'Dr Nadia Costa part. Costa revient.';
      final (r, restaure) = await aller(texte);
      expect(r.maskedText, 'Dr [NOM_1] part. [NOM_1.2] revient.');
      expect(restaure, texte);
    });
  });
}

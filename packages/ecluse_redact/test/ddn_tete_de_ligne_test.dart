import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1666 : « DDN : 28/08/1972 » en tête de ligne partait en
/// « [NOM_1] : [DATE_NAISSANCE_1] » (mesure P2-1661). Données synthétiques.
void main() {
  /// Ce que reçoit le LLM, restauration vérifiée.
  Future<String> masque(String texte, {Dossier? dossier}) async {
    final r = await Ecluse.redact(texte, dossier: dossier);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  group('« DDN » reste lisible, la date reste masquée', () {
    for (final etiquette in [
      'DDN : ',
      'DDN: ',
      'Ddn : ',
      'DDN\u00A0: ',
      'DDN\u202F: ',
      'DDN\t: ',
      '  DDN : ',
      'Sexe : F\nDDN : ',
    ]) {
      for (final date in ['28/08/1972', '280872', '3 avril 1941']) {
        test('$etiquette$date', () async {
          final lu = await masque('$etiquette$date');
          expect(lu, startsWith(etiquette));
          expect(lu, contains('[DATE_NAISSANCE_1]'));
          expect(lu, isNot(contains(date)));
        });
      }
    }

    test('le dossier n\'apprend pas « DDN »', () async {
      final d = Dossier();
      await masque('DDN : 28/08/1972', dossier: d);
      expect(
          await masque('La DDN est notée.', dossier: d), 'La DDN est notée.');
    });
  });

  // P2-1261 lit « prénom⏎patronyme » : « DDN » n'est pas ce patronyme.
  group('sous un prénom seul, « DDN » reste lisible', () {
    for (final avant in [
      'Julie\n',
      'Julie\r\n',
      'Patient : Julie\n',
      'Nom : Zelgof\nPrénom : Julie\n',
    ]) {
      for (final etiquette in ['DDN : ', 'Ddn : ', 'DDN\u00A0: ', 'DDN ']) {
        test('$avant$etiquette', () async {
          final lu = await masque('$avant${etiquette}28/08/1972');
          expect(lu, contains('\n$etiquette[DATE_NAISSANCE_1]'));
          expect(lu, isNot(contains('Julie')));
        });
      }
    }

    test('le patronyme à la ligne suivante reste masqué', () async {
      expect(await masque('Julie\nZelgof'), isNot(contains('Zelgof')));
    });
  });

  // Seul « DDN » seul est écarté : un nom en tête de ligne devant une date
  // reste masqué.
  group('les noms voisins restent masqués', () {
    for (final (texte, nom) in [
      ('Zelgof Julie : 28/08/1972', 'Zelgof'),
      ('ZELGOF : 28/08/1972', 'ZELGOF'),
      ('Morvaux DDN : 28/08/1972', 'Morvaux'),
      ('DDN : 28/08/1972 Mme Zelgof', 'Zelgof'),
      ('Ben DDN : 28/08/1972', 'Ben'),
    ]) {
      test(texte, () async {
        final avant = await Ecluse.redact(texte);
        expect(avant.maskedText.contains(nom), isFalse);
      });
    }
  });
}

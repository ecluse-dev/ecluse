import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1794 : « Naissance » suivi d'un séparateur de case. Données inventées.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  for (final sep in [';', ' ; ', ' : ', '\t', ' | ', ',', '";"']) {
    test('séparateur « ${sep.replaceAll('\t', '⇥')} »', () async {
      final guillemet = sep == '";"' ? '"' : '';
      for (final ligne in [
        '${guillemet}Naissance${sep}12/03/1951$guillemet',
        'Nom;Zelgof\n${guillemet}Naissance${sep}12 mars 1951$guillemet',
      ]) {
        final m = await masque(ligne);
        expect(m, contains('Naissance'), reason: m);
        expect(m, isNot(contains('1951')), reason: m);
      }
    });
  }

  test('en colonne « Markdown »', () async {
    expect(await masque('| Naissance | 12/03/1951 |'),
        '| Naissance | [DATE_NAISSANCE_1] |');
  });

  test('sans date, rien n’est masqué', () async {
    for (final texte in [
      'Naissance;à confirmer',
      'Naissance',
      'Depuis la naissance, 12/03/2024 reste la date de reprise.',
    ]) {
      expect(await masque(texte), texte);
    }
  });
}

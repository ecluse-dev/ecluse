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
      final seule =
          await masque('${guillemet}Naissance${sep}12/03/1951$guillemet');
      expect(seule, isNot(contains('1951')), reason: seule);
      // L'étiquette peut être masquée comme un nom, comme avant : « Naissance »
      // est aussi un patronyme, dans le doute on masque.
      final m = await masque(
          'Nom;Zelgof\n${guillemet}Naissance${sep}12 mars 1951$guillemet');
      expect(m, isNot(contains('1951')), reason: m);
    });
  }

  test('fiche en rangées et tableau « Markdown » : la date est masquée',
      () async {
    for (final texte in [
      'Nom;Zelgof\nNaissance;12/03/1951',
      '| Naissance | 12/03/1951 |',
    ]) {
      final m = await masque(texte);
      expect(m, isNot(contains('1951')), reason: m);
      expect(m, isNot(contains('Zelgof')), reason: m);
    }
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

  test('sonde : « Naissance » patronyme reste masqué', () async {
    for (final texte in [
      'Nom;Date\nNaissance;12/03/1951',
      'Nom|Date\nNaissance|12/03/1951',
      'Nom,Date\nNaissance,12/03/1951',
      'Nom;Né le\nNaissance;12/03/1951',
      'Nom;Entrée\nNaissance;12/03/2024\nZelgof;13/03/2024',
      'Naissance;12/03/1951;Julie',
      'Patient;Date\nZelgof;12/03/1951\nNaissance;01/02/2020\n',
      'Prénom;Entrée\nNaissance;12/03/1951\n',
      'Résident;Entrée\nNaissance;12/03/1951\n',
      'Nom de naissance;Date\nNaissance;12/03/1951\n',
    ]) {
      final m = await masque(texte);
      expect(m, isNot(contains('Naissance')), reason: m);
    }
    final m =
        await masque('Julie;Naissance;12/03/1951\nJulie Naissance est sortie.');
    expect(m.split('\n').first, isNot(contains('Naissance')), reason: m);
  });

  test('sonde : les longues suites de blancs restent linéaires', () async {
    final chrono = Stopwatch()..start();
    for (final blanc in ['\t', ' ']) {
      DateNaissanceDetector.celluleNaissance
          .allMatches('naissance;${blanc * 20000}x')
          .toList();
      DateNaissanceDetector.celluleNaissance
          .allMatches('naissance\t${blanc * 20000}lundi${blanc * 20000}x')
          .toList();
    }
    // Avant la correction : plus de 8 s par appel.
    expect(chrono.elapsed, lessThan(const Duration(seconds: 3)));
  });
}

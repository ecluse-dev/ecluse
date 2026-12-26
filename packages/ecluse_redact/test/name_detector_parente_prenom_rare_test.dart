import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1280 : « Son fils Priyan Aubvaux » (prénom absent des listes, patronyme
/// inconnu) partait en entier en clair. Personnes inventées.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  const parentes = [
    'Son fils', 'Sa fille', 'sa mère', 'son père', 'son mari', 'sa femme', //
    'Son épouse', 'sa compagne', 'son neveu', 'sa nièce', 'son gendre', //
    'leur petit-fils', 'sa belle-fille', 'mon voisin', 'Le fils', 'La fille', //
  ];

  test('prénom rare et patronyme inconnu derrière une parenté : masqués',
      () async {
    for (final p in parentes) {
      for (final nom in [
        'Priyan Aubvaux',
        'Soanig Quorvaux',
        'AUBVAUX Priyan',
        'Priyan AUBVAUX',
      ]) {
        final sortie = await masque('$p $nom appelle ce soir.');
        for (final mot in nom.split(' ')) {
          expect(sortie, isNot(contains(mot)), reason: '$p $nom');
        }
        expect(sortie, contains(p));
        expect(sortie, endsWith(' appelle ce soir.'));
      }
    }
  });

  test('apposition et adjectif de rang', () async {
    for (final t in [
      'Son fils, Priyan Aubvaux, appelle.',
      'Sa fille aînée Priyan Aubvaux appelle.',
    ]) {
      expect(await masque(t), isNot(contains('Priyan')), reason: t);
      expect(await masque(t), isNot(contains('Aubvaux')), reason: t);
    }
  });

  test('le patronyme appris est repris seul', () async {
    final s =
        await masque('Son fils Priyan Aubvaux appelle. Aubvaux rappellera.');
    expect(s, isNot(contains('Aubvaux')));
    final c =
        await masque('Son fils AUBVAUX Priyan appelle. Aubvaux rappellera.');
    expect(c, isNot(contains('Aubvaux')));
  });

  test('des mots ordinaires derrière une parenté restent lisibles', () async {
    for (final t in [
      'Son fils Très Agité ce matin.',
      'Sa fille Très Inquiète demande un rendez-vous.',
      'Son mari Toujours Absent depuis lundi.',
      'Sa mère Alzheimer Débutant selon le dossier.',
      'Son père Médecin Généraliste passera.',
      'Sa femme Rentre Demain.',
      'Son fils Sous Tutelle depuis mars.',
      'Sa fille Auxiliaire De Vie passe le matin.',
    ]) {
      expect(await masque(t), t);
    }
  });

  test('nom en trois parties : la suite reste masquée (sonde de #1889)',
      () async {
    for (final t in [
      'Son fils Priyan Martin Stelmont est venu.',
      'Sa fille Aubvaux Jean Priyan est venue.',
      'Le père Priyan Martin de la Quorvaux appelle.',
      'Sa mère Aubvaux Jean Le Gall appelle.',
      'Son fils Priyan Aubvaux Quorvaux appelle.',
    ]) {
      expect(await masque(t),
          matches(r'^\S+ \S+ \[NOM_1\] (?:est venue?|appelle)\.$'),
          reason: t);
    }
  });
}

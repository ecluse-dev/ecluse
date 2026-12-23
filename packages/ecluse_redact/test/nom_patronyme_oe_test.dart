import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-973 : un patronyme à « Œ » initial sortait en clair derrière « le dossier
/// de », « à la demande de » et « entretien avec ». Noms et phrases synthétiques.
void main() {
  const noms = [
    'Œstreval', 'Œuvrard', 'Œhlinger', 'Œrtel', 'Œlmann', //
    'Œsterlé', 'Œhlen', 'Œillard', 'Œuillet', 'Œchslin',
  ];
  const prenoms = ['Camille', 'Nadia', 'Karim', 'Lucie'];
  const tournures = [
    'Le dossier de {n} est complet.',
    'À la demande de {n}.',
    'Entretien avec {n} ce matin.',
    'Voir le dossier de {p} {n}.',
    'À la demande de {p} {n}, on reporte.',
  ];

  test('200 phrases : aucun patronyme à « Œ » en clair', () async {
    final restes = <String>[];
    for (var i = 0; i < 200; i++) {
      final nom = noms[i % noms.length];
      final phrase = tournures[i ~/ 40]
          .replaceAll('{n}', nom)
          .replaceAll('{p}', prenoms[(i ~/ 10) % prenoms.length]);
      final r = await Ecluse.redact(phrase);
      if (r.maskedText.contains(nom.substring(1))) restes.add(phrase);
    }
    expect(restes, isEmpty);
  });

  test('le patronyme appris par le dossier est masqué dans la pièce suivante',
      () async {
    final dossier = Dossier();
    await Ecluse.redact('Entretien avec Camille Œstreval.', dossier: dossier);
    final suite =
        await Ecluse.redact('Rappeler Œstreval demain.', dossier: dossier);
    expect(suite.maskedText, isNot(contains('Œstreval')));
  });

  test('« œ » au milieu d\'un patronyme : masqué en entier', () async {
    final r = await Ecluse.redact('Dr Lebœuf a rappelé.');
    expect(r.maskedText, 'Dr [NOM_1] a rappelé.');
  });

  test('les mots courants à « œ » ne deviennent pas des noms', () async {
    for (final phrase in const [
      'Entretien avec Œdème.',
      'Œil droit rouge, à la demande de son cœur.',
      'Œsophage inflammé, voir le dossier.',
    ]) {
      final r = await Ecluse.redact(phrase);
      expect(r.maskedText, phrase);
    }
    final r = await Ecluse.redact('Sœur Camille passe à 14h.');
    expect(r.maskedText, startsWith('Sœur '));
  });

  test('patronyme collé à un numéro de voie : l’adresse reste masquée',
      () async {
    for (final texte in [
      'Le dossier de Œuvrard-3 bis avenue Œhmichen.',
      'Entretien avec ŒDÈME’3 bis avenue Œhmichen.',
      'Le dossier de Œuvrard-3 rue du Sacré-Cœur, 39100 Dole.',
    ]) {
      final masque = (await Ecluse.redact(texte)).maskedText;
      expect(masque, isNot(contains('hmichen')), reason: texte);
      expect(masque, isNot(contains('Sacré')), reason: texte);
    }
  });

  test('mots courants en capitales et dérivés : pas lus comme des noms',
      () async {
    for (final mot in [
      'SŒUR',
      'ŒIL',
      'ŒDÈME',
      'Œillères',
      'Œstrogènes',
      'Œnologie',
      'Œnologues',
      'Œsophagite',
    ]) {
      final texte = 'Le dossier de $mot.';
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });
}

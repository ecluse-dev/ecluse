import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1860 : type + qualificatif + « de / des / du » + nom propre
/// (« clinique ophtalmologique de la Lanterne »). Noms inventés.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  const noms = [
    'Zorbelle',
    'Brimaval',
    'Kratirret',
    'Talvimont',
    'Saint-Fenne'
  ];
  const types = [
    'hôpital intercommunal de la',
    'clinique ophtalmologique de la',
    'établissement de santé mentale du',
    'association tutélaire des',
    'groupe hospitalier des',
    'école maternelle des',
    'cabinet dentaire mutualiste de',
    'pharmacie du',
    'Clinique ophtalmologique de l’',
  ];

  test('le nom derrière le complément ne part plus', () async {
    for (final nom in noms) {
      for (final type in types) {
        final blanc = type.endsWith('’') ? '' : ' ';
        final texte = 'Nous avons rencontré l’$type$blanc$nom lundi.';
        final sortie = await masque(texte);
        expect(sortie, isNot(contains(nom)), reason: texte);
        expect(sortie, endsWith(' lundi.'), reason: texte);
      }
    }
  });

  test('ce qui ne nomme aucun lieu reste lisible', () async {
    for (final texte in [
      'La maison de retraite la plus proche.',
      'Le centre social de la commune.',
      'Une association tutélaire du département.',
      'La pharmacie du quartier.',
      'La clinique de la Ville.',
      'L’association des Familles.',
      'La maison de Santé.',
      'Le foyer médicalisé de Jour.',
      'La pharmacie du Lundi.',
      'Une école maternelle du Département.',
      'Centre hospitalier de Gériatrie.',
      'Le centre médical de Psychiatrie.',
      'Le cabinet dentaire de Chirurgie.',
      'La pharmacie des Urgences.',
    ]) {
      expect(await masque(texte), texte);
    }
  });

  test('une personne derrière « de » reste lue comme une personne', () async {
    for (final texte in [
      'Le cabinet dentaire de Julie Zelgof.',
      'La pharmacie du Dr Zelgof.',
      'La maison d’accueil de Mme Zelgof.',
    ]) {
      final sortie = await masque(texte);
      expect(sortie, isNot(contains('Zelgof')), reason: texte);
      expect(sortie, isNot(contains('ETABLISSEMENT')), reason: texte);
    }
  });

  test('un prénom dans le complément : rien de changé, le nom est appris',
      () async {
    final d = Dossier();
    final un = await Ecluse.redact(
        'Le cabinet dentaire mutualiste de ZELGOF Julie.',
        dossier: d);
    expect(un.maskedText, isNot(contains('ZELGOF')));
    expect(un.maskedText, isNot(contains('ETABLISSEMENT')));
    final deux = await Ecluse.redact('Zelgof rappelle.', dossier: d);
    expect(deux.maskedText, isNot(contains('Zelgof')));
  });

  test('« Saint » suivi d’un prénom reste un nom de lieu', () async {
    expect(await masque('Vu à l’hôpital intercommunal de la Saint Jean.'),
        isNot(contains('Jean')));
  });

  test('la personne derrière une civilité est masquée et apprise', () async {
    final d = Dossier();
    final un = await Ecluse.redact(
        'Vu à la clinique ophtalmologique de la Zorbelle M. Zelgof.',
        dossier: d);
    expect(un.maskedText, isNot(contains('Zorbelle')));
    expect(un.maskedText, isNot(contains('Zelgof')));
    final deux = await Ecluse.redact('Zelgof rappelle.', dossier: d);
    expect(deux.maskedText, isNot(contains('Zelgof')));
  });

  test('sonde : une fonction devant le patronyme ne l’absorbe pas', () async {
    for (final complement in [
      'Kiné Zelgof', 'Kinésithérapeute Zelgof', 'Lanterne Patient Zelgof', //
      'Lanterne Usager Zelgof', 'Médecin\nZelgof',
    ]) {
      final texte = 'Cabinet médical de $complement suit le dossier.';
      expect(await masque(texte), isNot(contains('ETABLISSEMENT')),
          reason: texte);
    }
  });
}

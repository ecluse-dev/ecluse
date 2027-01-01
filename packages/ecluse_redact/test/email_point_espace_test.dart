import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1758 : « karim . balzuc@example.fr » ne laisse plus le prénom en clair
/// (mesure P2-1745). Noms inventés, graine 1758.
void main() {
  final alea = Random(1758);
  T un<T>(List<T> l) => l[alea.nextInt(l.length)];
  const prenoms = ['julie', 'karim', 'Sophie', 'LUCIEN', 'anne-lise', 'Zyhra'];
  const noms = ['zelgof', 'morvaux', 'Balzuc', 'oustry', 'vaudrin'];
  const blancs = [' . ', '\u00A0. ', ' .\u00A0', '  .  '];

  test('le début de la partie locale est masqué, dans trois contextes',
      () async {
    for (var i = 0; i < 100; i++) {
      final prenom = un(prenoms);
      final adresse = '$prenom${un(blancs)}${un(noms)}@example.fr';
      for (final texte in [
        'Mme Quertin : $adresse merci.',
        'Courriel : $adresse',
        'Nom;Courriel\nQuertin;$adresse',
      ]) {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains(prenom)), reason: 'cas $i');
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
    }
  });

  test('la forme « [at] » aussi', () async {
    final r = await Ecluse.redact('julie . balzuc [at] example.fr');
    expect(r.maskedText, isNot(contains('julie')));
  });

  test('ce qui précède un point de phrase reste lisible', () async {
    for (final (texte, reste) in [
      ('Voir p. 3 . jean@example.fr', 'Voir p. 3 . '),
      ('Courriel . jean@example.fr', 'Courriel . '),
      ('Écrire à Julie. paul@example.fr', 'Écrire à '),
      ('Dossier clos . jean.martin@example.fr', 'Dossier clos . '),
    ]) {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, startsWith(reste));
    }
  });

  // Sonde de #2434 : la civilité, masquée avec le nom, ne doit pas revenir.
  test('derrière une civilité, le nom et la civilité restent masqués',
      () async {
    for (final nom in [
      'M. Jean Morvaux',
      'Mme Zyhra Balzuc',
      'Madame Le Goff',
      'Mme de La Tour',
      'M. Vaudrin-Pellegat',
      'Mme Quertin',
      'M. Oustry',
      'Mr Jean Morvaux',
      'Mlle Awa Tisserel',
      'Mme Claire Pierre',
      'Mme Marie Rose',
      'M. Jean',
      'Madame Zyhra',
      'madame d’Aubrac',
    ]) {
      for (final (blanc, locale) in [
        (' . ', 'contact'),
        (' . ', 'balzuc'),
        ('\u00A0.\u00A0', 'morvaux'),
      ]) {
        final texte = '$nom$blanc$locale@example.fr. Il sera là demain.';
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, startsWith('[NOM_1]$blanc[EMAIL_1]'),
            reason: 'sonde');
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
    }
  });

  test('devant « Monsieur et Madame » aussi', () async {
    final r =
        await Ecluse.redact('Monsieur et Madame Oustry . contact@example.fr');
    expect(r.maskedText, 'Monsieur et [NOM_1] . [EMAIL_1]');
  });

  test('une boîte générique n’avale pas le mot qui précède', () async {
    for (final avant in [
      'Merci',
      'lundi',
      'Mairie de Dole',
      'CHU',
      'Bien reçu',
      'La clinique',
    ]) {
      for (final boite in ['contact', 'accueil', 'secretariat']) {
        final r = await Ecluse.redact('$avant . $boite@example.fr');
        expect(r.maskedText, endsWith(' . [EMAIL_1]'));
      }
    }
  });

  // Seconde sonde de #2434 : un nom complet devant « . adresse » reste un nom,
  // et le dossier l'apprend.
  test('au dossier, le nom devant l’adresse est encore appris', () async {
    for (final (premier, nom) in [
      ('BALZUC Karim', 'Balzuc'),
      ('Julie Morvaux', 'Morvaux'),
      ('MORVAUX Julie', 'Morvaux'),
      ('Dr Julie Morvaux', 'Morvaux'),
      ('Sophie Peldul', 'Peldul'),
      ('Jean-Pierre Quertin', 'Quertin'),
      ('Patient : Paul Quertin', 'Quertin'),
      ('Patient : Morvaux', 'Morvaux'),
      ('Patient : Peldul', 'Peldul'),
    ]) {
      final d = Dossier();
      await Ecluse.redact('$premier . balzuc@example.fr', dossier: d);
      final r = await Ecluse.redact('$nom dort.', dossier: d);
      expect(r.maskedText, isNot(contains(nom)), reason: premier);
    }
  });
}

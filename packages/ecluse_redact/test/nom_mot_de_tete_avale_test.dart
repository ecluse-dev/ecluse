import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1748 : « Vu Lucie Talnedon » formait un seul nom et rien n'établissait
/// « Talnedon » (mesure P2-1736). La première mention reste masquée en entier :
/// « Vu » est aussi un patronyme (sonde de la PR).
void main() {
  const tetes = [
    'Vu', 'Vue', 'Revu', 'Revue', 'Reçu', 'Reçue', 'Appelé', 'Appelée', //
    'Rdv', 'RDV', 'Patient', 'Patiente',
  ];

  // Patronymes inventés.
  const noms = ['Talnedon', 'Zelgaf', 'Saint-Quorvan'];

  for (final tete in tetes) {
    test('$tete : le patronyme est repris, même texte et pièce suivante',
        () async {
      for (final nom in noms) {
        final r = await Ecluse.redact('$tete Lucie $nom. $nom a mal dormi.');
        expect(r.maskedText, isNot(contains(nom)));

        final d = Dossier();
        final p1 = await Ecluse.redact('$tete Lucie $nom.', dossier: d);
        final p2 = await Ecluse.redact('$nom a mal dormi.', dossier: d);
        d.fermer();
        expect(p1.maskedText, '[NOM_1].');
        expect(p2.maskedText, isNot(contains(nom)));
      }
    });
  }

  // Sonde : le mot de tête lu comme patronyme reste masqué.
  for (final texte in const [
    'Vu Julie Infirmière',
    'Vu Julie Anh-Thu',
    'VU Julie Talnedon',
  ]) {
    test('reste masqué en entier : $texte', () async {
      expect((await Ecluse.redact(texte)).maskedText, '[NOM_1]');
    });
  }

  // P2-1831 : le jeton ne franchit pas la tabulation.
  test('reste masqué en entier : Vu⇥Lucie Talnedon', () async {
    expect((await Ecluse.redact('Vu\tLucie Talnedon')).maskedText,
        '[NOM_1]\t[NOM_2]');
  });

  test('reste masqué : Patient Julie Née le, Reçu Julie Domicile', () async {
    expect((await Ecluse.redact('Patient Julie Née le 03/04/1951')).maskedText,
        '[NOM_1] le [DATE_NAISSANCE_1]');
    expect(
        (await Ecluse.redact('Reçu Julie Domicile 25000 Besançon')).maskedText,
        '[NOM_1] [ADRESSE_1]');
  });

  // Sonde : un mot d'usage derrière le prénom n'est pas appris.
  for (final mot in const [
    'Infirmière', 'Aide-soignante', 'Lundi', 'Kinésithérapeute', 'Présent', //
    'Chambre', 'Bâtiment', 'Merci', 'Hier', 'Bonjour', 'Retour', 'Suite', //
    'Cardiologie', 'Matin', 'Présente', 'Née', 'Domicile', 'Midi', //
    'Pédiatrie', 'Lyon', 'Besançon',
  ]) {
    test('« $mot » n’est repris ni dans le texte ni à la pièce suivante',
        () async {
      for (final tete in const ['Vu', 'Patient', 'Reçu', 'Appelé', 'Revue']) {
        final d = Dossier();
        final p1 =
            await Ecluse.redact('$tete Julie $mot. $mot à noter.', dossier: d);
        final p2 = await Ecluse.redact('$mot à noter.', dossier: d);
        d.fermer();
        expect(p1.maskedText, endsWith(' $mot à noter.'), reason: tete);
        expect(p2.maskedText, '$mot à noter.', reason: tete);
      }
    });
  }
}

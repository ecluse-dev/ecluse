// P2-1683 : prénom en tête de ligne devant un horaire ou un poste. Toutes les
// personnes sont inventées.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  test('le prénom est masqué devant un poste ou une heure', () async {
    for (final (texte, attendu) in [
      ('Ylan de nuit.', '[NOM_1] de nuit.'),
      ('Ylan de jour.', '[NOM_1] de jour.'),
      ('Ylan d’après-midi.', '[NOM_1] d’après-midi.'),
      ('Ylan du matin, à confirmer.', '[NOM_1] du matin, à confirmer.'),
      ('Ylan 14h : prise de tension.', '[NOM_1] 14h : prise de tension.'),
      ('Ylan 14:30 : pansement.', '[NOM_1] 14:30 : pansement.'),
      (
        'Ylan à 7h30 pour la prise de sang.',
        '[NOM_1] à 7h30 pour la prise de sang.'
      ),
      ('Ylan jusqu’à 21h.', '[NOM_1] jusqu’à 21h.'),
      ('Vu hier.\nYlan de nuit.', 'Vu hier.\n[NOM_1] de nuit.'),
    ]) {
      expect(await masque(texte), attendu, reason: texte);
    }
  });

  test('un autre prénom plus loin ne fait pas reperdre celui de tête',
      () async {
    for (final (texte, attendu) in [
      ('Ylan du matin, puis Paul.', '[NOM_1] du matin, puis [NOM_2].'),
      (
        'Ylan de nuit, Josette Brelard.',
        '[NOM_1] de nuit, [NOM_2].',
      ),
      (
        'Ylan 14h : vu avec Paul.\nYlan de nuit, puis Josette.',
        '[NOM_1] 14h : vu avec [NOM_2].\n[NOM_1] de nuit, puis [NOM_3].',
      ),
    ]) {
      expect(await masque(texte), attendu, reason: texte);
    }
  });

  test('mots, calendrier et autres suites restent lisibles', () async {
    for (final texte in [
      'Kiné à 14h.',
      'Remise à 14h.',
      'Sondes 14h : à changer.',
      'Lundi de nuit.',
      'Ven 14h.',
      'Sam de nuit.',
      'Prune de jour.',
      'Ylan de la chambre.',
      'Ylan 14 personnes.',
      'Ylan à 25h.',
      'Ylan\n14h : prise de tension.',
    ]) {
      expect(await masque(texte), texte, reason: texte);
    }
  });

  test('un prénom seul devant un horaire n’est pas repris du dossier',
      () async {
    final dossier = Dossier();
    await Ecluse.redact('Ylan de nuit.', dossier: dossier);
    const texte = 'Le scanner est à 14h.';
    expect((await Ecluse.redact(texte, dossier: dossier)).maskedText, texte);
  });
}

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1679 (mesure `agent/specs/P2-1645.md`) : « Pt Zelgof » et « Rés. Zelgof »
/// laissaient le patronyme en clair, 199 et 200 fois sur 200.
void main() {
  test('le nom derrière « Pt » ou « Rés. » est masqué et restauré', () async {
    for (final p in ['Pt', 'PT', 'Rés.', 'RÉS.']) {
      for (final t in [
        '$p Zelgof vu ce matin.',
        'Pansement refait chez $p Zelgof à 9 h.',
        '$p Zelgof, constantes stables.',
        'Appel du labo pour $p Zelgof',
      ]) {
        final r = await Ecluse.redact(t);
        expect(r.maskedText, isNot(contains('Zelgof')), reason: t);
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
      }
    }
  });

  test('le nom est repris seul, dans le texte et la pièce suivante', () async {
    final d = Dossier();
    final un =
        await Ecluse.redact('Rés. Zelgof dort. Zelgof a mangé.', dossier: d);
    expect(un.maskedText, isNot(contains('Zelgof')));
    final deux = await Ecluse.redact('Zelgof a mangé.', dossier: d);
    expect(deux.maskedText, isNot(contains('Zelgof')));
  });

  test('ce qui n’est pas une personne reste lisible', () async {
    for (final t in [
      'Rés. Les Lilas, bâtiment B.',
      'Pt INR à refaire.',
      'Pt Diabétique vu ce matin.',
      'Police 11 pt Calibri.',
      'Titre en 14 Pt Arial.',
      'Pts Total : 12.',
      'Sept Zelgof',
      'Pt Info Famille',
      'Rés. Négatif à ce jour',
      'Rés. Autonomie Les Tilleuls',
    ]) {
      expect((await Ecluse.redact(t)).maskedText, t, reason: t);
    }
  });

  test('une étiquette de formulaire ou un examen reste lisible', () async {
    for (final t in [
      'Pt NIR : 1 85 05 25 056 001 08',
      'Pt IPP : 123456',
      'Pt Mail : a.b@exemple.fr',
      'Pt Médecin : à préciser',
      'Pt Sécurité à faire lundi.',
      'Rés. Biologie à voir.',
      'RÉS. Total en hausse.',
      'Pt Budget lundi.',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, isNot(contains('[NOM_')), reason: t);
    }
  });
}

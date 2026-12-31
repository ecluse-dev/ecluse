import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1669 (mesure `agent/specs/P2-1658.md`) : « au lieu-dit La Combe au
/// Loup » laissait « au » et une partie du nom hors de l'adresse.
void main() {
  test('« lieu-dit X, code postal commune » est masqué en entier', () async {
    for (final t in [
      'Adresse : au lieu-dit La Combe au Loup, 90000 Belfort.',
      'Demeurant au lieu-dit Les Grandes Vignes, 39100 Dole.',
      'Il habite Lieu-dit Sous la Roche, 25000 Besançon.',
      'Adresse : lieu-dit Le Moulin Neuf, 70000 Vesoul.',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText,
          matches(r'^\S+( habite)? :? ?\[ADRESSE_1\], \[ADRESSE_2\]\.$'),
          reason: t);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }
  });

  test('sans le mot « lieu-dit », la phrase reste', () async {
    const t = 'Le moulin neuf tourne depuis 3 ans.';
    expect((await Ecluse.redact(t)).maskedText, t);
  });

  test('le nom d’une personne derrière le lieu reste masqué', () async {
    for (final t in [
      'Adresse : lieu-dit Les Vauges chez Mme Quorvaux, 25000 Besançon.',
      'Adresse : lieu-dit Les Vauges sur M. Quorvaux, 25000 Besançon.',
    ]) {
      expect((await Ecluse.redact(t)).maskedText, isNot(contains('Quorvaux')),
          reason: t);
    }
  });

  // Sonde de #2357 : le motif allongé mordait sur une seconde adresse déjà
  // lue, et tout le lieu-dit était alors écarté.
  test('une seconde adresse derrière ne fait pas perdre le lieu-dit', () async {
    for (final t in [
      'Adresse : lieu-dit Les Pins au Chemin des Vignes, 70000 Vesoul',
      'Adresse : lieu-dit Les Pins au Clos Fleuri, 70000 Vesoul',
      'Adresse : lieu-dit Les Pins de la Rue des Lilas 25000 Besançon',
      'Adresse : lieu-dit Les Pins de la Route de Gray, 70000 Vesoul',
      'Lieu-dit Les Pins au Lotissement Les Vergers, 70000 Vesoul',
      'Lieu-dit Les Pins au Hameau des Vergers, 70000 Vesoul',
      'Adresse : lieu-dit La Combe au Loup de la Route de Gray, 70000 Vesoul',
      'Adresse : lieu-dit Les Pins au Chemin des Vignes\n70000 Vesoul',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, isNot(contains('Pins')), reason: t);
      expect(r.maskedText, isNot(contains('Combe')), reason: t);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }
  });

  test('derrière « au », une civilité ou une initiale ne fait pas le lieu',
      () async {
    for (final (t, reste) in [
      ('Adresse : lieu-dit Les Pins au J. Zelgof', ' au J. Zelgof'),
      ('Adresse : lieu-dit La Combe au Docteur Zelgof', ' au Docteur'),
    ]) {
      expect((await Ecluse.redact(t)).maskedText, contains(reste), reason: t);
    }
  });
}

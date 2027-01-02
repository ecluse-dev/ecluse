import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1840 (mesure P2-1828) : la liste des personnes du service, une lettre
/// doublée ou deux lettres voisines échangées, entrées d'au moins six lettres.
void main() {
  Future<String> masque(String texte, List<String> liste) async {
    final d = Dossier(patronymesConnus: PatronymesConnus(liste));
    final r = await Ecluse.redact(texte, dossier: d);
    expect(d.restore(r.maskedText), texte);
    d.fermer();
    return r.maskedText;
  }

  test('lettre doublée ou deux lettres échangées : masqué', () async {
    for (final (entree, ecrit) in [
      ('Zelgof', 'Zelggof'),
      ('Zelgof', 'Zeglof'),
      ('Zelgof', 'ZELGGOF'),
      ('Zelgof', 'zeglof'),
      ('Vorlinet', 'Vorllinet'),
      ('Vorlinet', 'Vorilnet'),
      ('Maëlric', 'Maelirc'),
      ('Julie Quervaz', 'Queravz'),
    ]) {
      for (final t in [
        'Vu $ecrit ce matin.',
        '$ecrit a mal dormi.',
        'Appel de Mme $ecrit, 25000 Besançon.',
      ]) {
        final r = await masque(t, [entree]);
        expect(r, isNot(contains(ecrit)), reason: '$t → $r');
      }
    }
  });

  test('entrée de moins de six lettres, autre faute : rien de plus', () async {
    for (final (entree, ecrit) in [
      ('Zorba', 'Zorrba'), // cinq lettres
      ('Zorba', 'Zobra'),
      ('Martin', 'matin'), // lettre oubliée : non couverte
      ('Zelgof', 'Zelgov'), // lettre voisine : non couverte
      ('Zelgof', 'Zelgggof'), // deux lettres de trop
    ]) {
      final t = 'Le $ecrit est noté.';
      final sans = await Ecluse.redact(t);
      expect(await masque(t, [entree]), sans.maskedText, reason: t);
    }
  });

  test('plusieurs lignes fautives, relues ensemble (P2-1868)', () async {
    final texte = [
      for (var i = 0; i < 40; i++) ...[
        'Vu Zelggof ce matin.',
        'Rien à signaler.\r',
        'Appel de Mme Zeglof',
      ],
    ].join('\n');
    final r = await masque(texte, ['Zelgof']);
    expect(r.toLowerCase(), isNot(anyOf(contains('zelg'), contains('zegl'))));
    expect(r, contains('Rien à signaler.'));
  });

  test('sans liste, rien ne change', () async {
    const t = 'Zelggof et Zeglof sont passés.';
    expect((await Ecluse.redact(t)).maskedText, await masque(t, const []));
  });

  test('la variante d’une pièce n’entre pas dans la liste du dossier',
      () async {
    final d = Dossier(patronymesConnus: PatronymesConnus(['Zelgof']));
    await Ecluse.redact('Vu zeglof.', dossier: d);
    final r = await Ecluse.redact('Le dossier de Zelgof.', dossier: d);
    expect(r.maskedText, isNot(contains('Zelgof')));
    d.fermer();
  });

  test('jamais moins masqué qu’avec la même liste et le nom intact (sonde)',
      () async {
    for (final (texte, suivant) in [
      ('Zelggof Balzuc Tessandier', 'Tessandier'),
      ('Vu Zeglof Balzuc Tessandier ce matin.', 'Tessandier'),
      ('Présents : Zelggof Balzuc Delvaux', 'Delvaux'),
      ('Zelggof Balzuc, Delvaux', 'Delvaux'),
      ('Zeglof Balzuc Vesoul', 'Vesoul'),
      ('Chambre 12 Zelgfo Balzuc Kerlilin', 'Kerlilin'),
    ]) {
      // « Balzuc » + [suivant] est masqué sans la faute reconnue : il le reste.
      final sans = await Ecluse.redact(texte);
      final r = await masque(texte, ['Zelgof', 'Balzuc']);
      if (!sans.maskedText.contains(suivant)) {
        expect(r, isNot(contains(suivant)), reason: '$texte → $r');
      }
    }
  });
}

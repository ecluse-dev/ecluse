import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1832 : « Mmes Prénom Nom, … » — le patronyme partait en clair.
/// Noms inventés.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  test('le patronyme de chaque élément est masqué', () async {
    for (final t in [
      'Mmes Fatou Diarrassouba, Julie Zelgof et Awa Quorvaux sont présentes.',
      'MM. Karim Zelgof, Paul Quorvaux.',
      'Mmes Blimonde Vorzak et Zelgof.',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText,
          isNot(matches(RegExp('Diarrassouba|Zelgof|Quorvaux|Vorzak'))),
          reason: t);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }
  });

  test('prénom connu : le patronyme est repris dans le texte et le dossier',
      () async {
    final d = Dossier();
    final r = await Ecluse.redact(
        'Mmes Julie Vorzak arrivent.\nVorzak sort. VORZAK dort.',
        dossier: d);
    expect(r.maskedText.toLowerCase(), isNot(contains('vorzak')));
    final suite = await Ecluse.redact('Vorzak rappelle.', dossier: d);
    expect(suite.maskedText, isNot(contains('Vorzak')));
  });

  test('ce que la liste masquait déjà le reste (sonde)', () async {
    for (final (t, mot) in [
      ('MM. Jean Pierre Vorzak et Paul Morel\nVorzak : chute.', 'Vorzak'),
      ('Mmes Julie Zelgof Martin et Awa Balzuc.\nFille de Zelgof.', 'Zelgof'),
      ('MM. Paul Durand et Marc Cadet sont présents.', 'Cadet'),
      ('Mmes Claire Zorbel et MM. Telmoz et Brivanne.', 'Brivanne'),
    ]) {
      expect(await masque(t), isNot(contains(mot)), reason: t);
    }
  });

  test('étiquettes, communes, jours et formules : lisibles', () async {
    expect(await masque('Mmes Julie Zelgof Tél : 06 39 98 12 34'),
        contains(' Tél : '));
    expect(await masque('MM. Zelgof de Besançon'), endsWith(' de Besançon'));
    expect(await masque('Mmes Julie Zelgof, Lundi'), endsWith(', Lundi'));
    for (final t in [
      'Mmes et MM. les membres du conseil.',
      'Messieurs les directeurs.',
      'Mesdames, Messieurs,',
    ]) {
      expect(await masque(t), t);
    }
    expect(await masque('Mmes Julie Zelgof Présentes, absentes.'),
        endsWith(' Présentes, absentes.'));
  });
}

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1832 : « Mmes Prénom Nom, … » — le patronyme partait en clair.
/// Noms inventés.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  test('prénom connu : une entité par personne', () async {
    expect(
        await masque('Mmes Fatou Diarrassouba, Julie Zelgof et Awa Quorvaux '
            'sont présentes.'),
        'Mmes [NOM_1], [NOM_2] et [NOM_3] sont présentes.');
    expect(await masque('MM. Karim Zelgof, Paul Quorvaux.'),
        'MM. [NOM_1], [NOM_2].');
  });

  test('prénom hors liste : le patronyme est masqué à part', () async {
    final sortie = await masque('Mmes Blimonde Vorzak et Zelgof.');
    expect(sortie, 'Mmes [NOM_1] [NOM_2] et [NOM_3].');
  });

  test('restauration exacte, reprise dans le dossier', () async {
    final d = Dossier();
    const t = 'Mmes Blimonde Vorzak arrivent. Blimonde dort. Vorzak sort.';
    final r = await Ecluse.redact(t, dossier: d);
    expect(r.maskedText, isNot(contains('Vorzak')));
    expect(r.maskedText, isNot(contains('Blimonde')));
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
    final suite = await Ecluse.redact('Vorzak rappelle.', dossier: d);
    expect(suite.maskedText, isNot(contains('Vorzak')));
  });

  test('formules sans nom : lisibles', () async {
    for (final t in [
      'Mmes et MM. les membres du conseil.',
      'Messieurs les directeurs.',
      'Mesdames, Messieurs,',
    ]) {
      expect(await masque(t), t);
    }
  });

  test('un mot courant après le nom reste lisible', () async {
    expect(await masque('Mmes Julie Zelgof Présentes, absentes.'),
        'Mmes [NOM_1] Présentes, absentes.');
  });
}

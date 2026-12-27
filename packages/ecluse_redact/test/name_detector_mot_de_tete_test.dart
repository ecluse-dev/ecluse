import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1497 (fiche 1 de P2-1476) : « Mme appelle Zorbavel » masquait le mot et
/// laissait le nom en clair. Noms inventés, absents des fichiers de l'Insee.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  const mots = [
    'appelle',
    'note',
    'pour',
    'chez',
    'après',
    'aujourd’hui',
    'aujourd\'hui',
    'peut-être',
    'et',
    'bien',
    'vérifie'
  ];
  const civilites = ['Mme', 'M.', 'Madame', 'Monsieur', 'Mlle', 'Dr'];

  test('le nom derrière un mot de tête en minuscules est masqué', () async {
    for (final civilite in civilites) {
      for (final mot in mots) {
        for (final avant in ['', 'La fiche dit ', 'Suivi : ', '- ']) {
          final t = '$avant$civilite $mot Zorbavel, à la réunion.';
          final r = await Ecluse.redact(t);
          expect(r.maskedText, isNot(contains('Zorbavel')), reason: t);
          expect(r.maskedText, endsWith(', à la réunion.'), reason: t);
        }
      }
    }
  });

  test('positions : l’entité couvre exactement le nom', () async {
    const t = 'Mme pour Zorbavel.';
    final r = await Ecluse.redact(t);
    final e = r.entities.single;
    expect((e.start, e.end), (t.indexOf('Zorbavel'), t.length - 1));
  });

  test('prénom et nom sont masqués tous les deux', () async {
    final r = await masque('Mme pour Vaudrissel Quimerlo, demain.');
    expect(r, isNot(contains('Vaudrissel')));
    expect(r, isNot(contains('Quimerlo')));
  });

  test('rien n’est démasqué : le mot masqué le reste', () async {
    expect(await masque('Mme appelle Zorbavel.'), isNot(contains('appelle')));
  });

  test('rejets : ce qui suit le mot n’est pas un nom', () async {
    for (final t in [
      'Mme pour Lundi, à la réunion.',
      'Mme pour Janvier, à la réunion.',
      'Mme avec Madame.',
      'Mme pour EHPAD, à voir.',
      'Mme chez Elle ce soir.',
      'Mme pour SAMU, à voir.',
      'Mme chez Merci, à voir.',
      'Mme chez Bonjour, à voir.',
      'Mme et Dr-FR96, à voir.',
    ]) {
      final r = await Ecluse.redact(t);
      final dernier = t.split(' ')[2].replaceAll(RegExp(r'[.,]'), '');
      expect(r.maskedText, contains(dernier), reason: t);
    }
  });

  test('une fonction derrière la civilité n’est pas touchée', () async {
    final r = await masque('Mme la directrice Zorbavel est là.');
    expect(r, startsWith('Mme la directrice '));
    expect(r, isNot(contains('Zorbavel')));
  });
}

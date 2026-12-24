import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1034 : restes de P2-1002. L'adresse accentuée reste masquée en entier,
/// et ce que la lecture précédente masquait ou apprenait n'est pas perdu.
/// Tout est inventé.
void main() {
  const noms = [
    'Dupré', 'Lefèvre', 'Quorvaux', 'Morvandel', 'Vasseur', //
    'Bréval', 'Lambert', 'Girardot',
  ];
  const amorces = ['Mme', 'M.', 'Madame', 'Dr', 'Zélie', 'Jean'];
  const locales = ['martin', 'contact', 'zoé', 'hélène.roy'];

  test('le patronyme devant une adresse accentuée reste appris par le dossier',
      () async {
    final enClair = <String>[];
    for (final nom in noms) {
      for (final amorce in amorces) {
        for (final locale in locales) {
          final dossier = Dossier();
          final piece = '$amorce $nom.$locale@exemple.fr';
          final r = await Ecluse.redact(piece, dossier: dossier);
          expect(r.maskedText, isNot(contains('exemple.fr')));
          expect(Ecluse.restore(r.maskedText, r.mapping), piece);
          final suite = await Ecluse.redact('Vu $nom lundi.', dossier: dossier);
          // Ce que la lecture précédente apprenait, lue telle quelle.
          final temoin = Dossier();
          final attendu =
              await EmailDetector.sansPartieLocaleAccentuee(() async {
            await Ecluse.redact(piece, dossier: temoin);
            return Ecluse.redact('Vu $nom lundi.', dossier: temoin);
          });
          if (!attendu.maskedText.contains(nom) &&
              suite.maskedText.contains(nom)) {
            enClair.add(piece);
          }
        }
      }
    }
    expect(enClair, isEmpty, reason: enClair.take(5).join(' | '));
  });

  test('cas de la fiche', () async {
    final dossier = Dossier();
    await Ecluse.redact('Mme Dupré.martin@exemple.fr', dossier: dossier);
    final r = await Ecluse.redact('Vu Dupré lundi.', dossier: dossier);
    expect(r.maskedText, isNot(contains('Dupré')));
  });

  for (final (nom, texte) in [
    ('un point', 'andré@exemple.fr.jean@quorvaux.fr'),
    ('rien', 'andré@exemple.frjean@quorvaux.fr'),
    ('un tiret', 'Copie : zoé@exemple.fr-jean.martin@exemple.fr merci.'),
    ('rien, sans point', 'rené@exemple.frquorvaux@exemple.fr'),
  ]) {
    test('deux adresses collées par $nom : rien d\'une adresse en clair',
        () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains('@')), reason: r.maskedText);
      expect(r.maskedText, isNot(contains('quorvaux')));
      expect(r.maskedText, isNot(contains('.fr')));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  test('adresse accentuée : toujours une seule entité, entière', () async {
    const texte = 'Écrire à hélène.quorvaux@exemple.fr avant midi.';
    final lues = await Ecluse.detect(texte);
    expect(lues.map((e) => e.value), ['hélène.quorvaux@exemple.fr']);
  });
}

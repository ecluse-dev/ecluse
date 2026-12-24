import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1035 : un patronyme à « Œ » relu (P2-973) puis repris dans une adresse la
/// rognait (« 8 rue » en clair). Tout est synthétique.
void main() {
  Future<String> masque(String texte, [Dossier? dossier]) async =>
      (await Ecluse.redact(texte, dossier: dossier)).maskedText;

  group('une adresse masquée sans la relecture reste entière', () {
    // (texte, morceaux que rien ne doit laisser lisibles)
    const cas = [
      (
        'Entretien avec Œhlinger.\n8 rue Œhlinger 39100 Dole',
        ['8 rue', 'Dole']
      ),
      ('8 rue Œhlinger 39100 Dole. Entretien avec Œhlinger.', ['8 rue']),
      (
        '8 rue Œhlinger 39100 Dole Œstreval. Entretien avec Œstreval.',
        ['8 rue', 'hlinger']
      ),
      (
        '4 rue Œuvrard 25000 Besançon Œlmann. Voir le dossier de Œlmann.',
        ['4 rue', 'uvrard']
      ),
      (
        '8 rue du Sacré-Cœur 39100 Dole Œstreval et À la demande de ŒSTREVAL.',
        ['8 rue', 'Sacré', 'œur']
      ),
    ];
    for (final (texte, interdits) in cas) {
      test(texte, () async {
        final sortie = await masque(texte);
        for (final interdit in interdits) {
          expect(sortie, isNot(contains(interdit)));
        }
      });
    }
  });

  test('le patronyme derrière l\'introducteur reste masqué', () async {
    final sortie =
        await masque('Entretien avec Œhlinger.\n8 rue Œhlinger 39100 Dole');
    expect(sortie, 'Entretien avec [NOM_1].\n[ADRESSE_1]');
  });

  test('dossier : le nom appris ne rogne pas l\'adresse suivante', () async {
    final dossier = Dossier();
    await masque('Entretien avec Œhlinger.', dossier);
    expect(await masque('8 rue Œhlinger 39100 Dole', dossier), '[ADRESSE_1]');
  });

  test('dossier : le nom appris reste masqué hors de l\'adresse', () async {
    final dossier = Dossier();
    await masque('Entretien avec Œhlinger.', dossier);
    final sortie = await masque('Le dossier de Œhlinger est complet.', dossier);
    expect(sortie, isNot(contains('hlinger')));
  });

  test('la restauration rend le texte d\'origine', () async {
    const texte = 'Entretien avec Œhlinger.\n8 rue Œhlinger 39100 Dole';
    final resultat = await Ecluse.redact(texte);
    expect(Ecluse.restore(resultat.maskedText, resultat.mapping), texte);
  });
}

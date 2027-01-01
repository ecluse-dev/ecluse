import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// Noms synthétiques, inventés par syllabes.
Future<String> _piece2(String piece1, String piece2) async {
  final dossier = Dossier();
  await Ecluse.redact(piece1, dossier: dossier);
  final r = await Ecluse.redact(piece2, dossier: dossier);
  dossier.fermer();
  return r.maskedText;
}

void main() {
  group('P2-1733 : le dossier apprend aussi le premier mot de « Mme A B »', () {
    for (final forme in [
      'Zelgof Tulvec',
      'Zelgof Tulvec Julie',
      'Julie Zelgof Tulvec',
    ]) {
      test('« Mme $forme »', () async {
        final suite = await _piece2(
            'Mme $forme est passée.', 'Zelgof dort. Tulvec a mangé.');
        expect(suite, isNot(contains('Zelgof')));
        expect(suite, isNot(contains('Tulvec')));
      });
    }

    test('un mot courant n’est pas appris en plus', () async {
      for (final mot in ['Soins', 'Petit', 'Salle', 'Bilan', 'Accueil']) {
        expect(await _piece2('Mme $mot Tulvec est passée.', '$mot à revoir.'),
            '$mot à revoir.');
      }
    });
  });
}

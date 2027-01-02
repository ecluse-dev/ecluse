import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1854 : un nom à particule de la liste du service reste un seul nom quand
/// ses mots sont séparés par une espace insécable, une tabulation ou deux
/// espaces, et que son accent manque (sonde de #2516). Noms inventés.
const _blancs = {
  'insécable': '\u00a0',
  'tabulation': '\t',
  'deux espaces': '  ',
  'fine insécable': '\u202f',
};

Future<(String, String)> _masque(String texte, String entree,
    {required bool commeLaPage}) async {
  final connus = PatronymesConnus([entree]);
  final d = Dossier(patronymesConnus: connus);
  if (commeLaPage) d.ajouterNomsDejaMasques(connus);
  final r = await Ecluse.redact(texte, dossier: d);
  return (r.maskedText, d.restore(r.maskedText));
}

void main() {
  for (final commeLaPage in [false, true]) {
    group(commeLaPage ? 'voie de la page' : 'Dossier seul', () {
      for (final MapEntry(key: nom, value: blanc) in _blancs.entries) {
        for (final (entree, avant, apres) in const [
          ('Le Gôff', 'Le', 'Goff'),
          ('Le Goff', 'Le', 'Gôff'),
          ('Le Gôff', 'LE', 'GOFF'),
          ('de La Brinière', 'de La', 'Briniere'),
        ]) {
          test('$nom : liste « $entree », texte « $avant $apres »', () async {
            final texte = 'Appel de $avant$blanc$apres ce soir.';
            final (masque, restaure) =
                await _masque(texte, entree, commeLaPage: commeLaPage);
            expect(masque, isNot(contains(apres)));
            expect(restaure, texte);
          });
        }
      }

      // La clé d'un nom ne traverse jamais une ligne.
      test('deux lignes ne font pas un nom', () async {
        const texte = 'Mot rapporté : le\ngoff';
        final (masque, _) =
            await _masque(texte, 'Le Goff', commeLaPage: commeLaPage);
        expect(masque, texte);
      });
    });
  }

  // La page reprend aussi les noms écrits tout en minuscules (P2-1279).
  for (final MapEntry(key: nom, value: blanc) in _blancs.entries) {
    for (final entree in ['Le Goff', 'Le Gôff']) {
      test('page, minuscules, $nom : liste « $entree »', () async {
        final texte = 'Appel de le${blanc}goff ce soir.';
        final (masque, restaure) =
            await _masque(texte, entree, commeLaPage: true);
        expect(masque, isNot(contains('goff')));
        expect(restaure, texte);
      });
    }
  }
}

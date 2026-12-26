import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1190 : tout en capitales, un mot courant homonyme d'un patronyme du
/// dossier reste lisible derrière un déterminant, un pronom ou un auxiliaire.
/// Textes inventés.
Future<String> _suite(String premiere, String suivante) async {
  final dossier = Dossier();
  addTearDown(dossier.fermer);
  await Ecluse.redact(premiere, dossier: dossier);
  return (await Ecluse.redact(suivante, dossier: dossier)).maskedText;
}

void main() {
  const lisibles = {
    'Petit': 'IL A EU UN PETIT MALAISE.',
    'Porte': 'IL PORTE SES LUNETTES.',
    'Court': 'LE SÉJOUR SERA COURT.',
    'Doux': 'LE TEMPS EST DOUX.',
    'Grand': 'IL DORT DANS LE GRAND LIT.',
    'Marchand': 'IL EST PARTI CHEZ LE MARCHAND.',
    'Boulanger': 'IL VA CHEZ LE BOULANGER.',
    'Fontaine': 'ON BOIT À LA FONTAINE.',
    'Berger': 'LE BERGER PASSE LE SOIR.',
    'Chevalier': 'IL JOUE AVEC UN CHEVALIER EN BOIS.',
    'Potier': 'VISITE CHEZ LE POTIER.',
    'Meunier': 'LE MEUNIER EST PASSÉ.',
  };

  for (final MapEntry(key: nom, value: phrase) in lisibles.entries) {
    test('$nom : le mot courant reste lisible dans la pièce suivante',
        () async {
      final sortie = await _suite('Mme $nom est arrivée.', phrase);
      expect(sortie, contains(nom.toUpperCase()));
    });
  }

  group('le nom reste masqué', () {
    for (final (premiere, suivante) in [
      ('Mme Petit est arrivée.', 'VU MME PETIT HIER.'),
      ('Mme Petit est arrivée.', 'PETIT REFUSE TOUT.'),
      ('Mme Le Petit est arrivée.', 'VU LE PETIT HIER.'),
      ('Vu M. Le Berger.', 'VU LE BERGER HIER.'),
      ('Nom : Le Grand', 'VU LE GRAND HIER.'),
      ('M. La Porte est là.', 'VU LA PORTE HIER.'),
      ('Mme Porte est là.', 'SOLÈNE DE LA PORTE EST LÀ.'),
    ]) {
      test('$premiere puis $suivante', () async {
        final sortie = await _suite(premiere, suivante);
        expect(sortie, matches(RegExp(r'\[NOM_[0-9.]+\]')));
        final mot = suivante.split(' ').firstWhere(
            (m) => ['PETIT', 'BERGER', 'GRAND', 'PORTE'].contains(m));
        expect(sortie, isNot(contains(mot)));
      });
    }
  });

  test('seul le mot courant est rendu : la suite de l’empan reste masquée',
      () async {
    final sortie =
        await _suite('Mme Petit est arrivée.', 'IL A EU UN PETIT MALAISE.');
    expect(sortie, matches(RegExp(r'^IL A EU UN PETIT \[NOM_[0-9.]+\]\.$')));
  });

  test('casse ordinaire : rien ne change', () async {
    final sortie = await _suite('Mme Petit est arrivée.', 'Vu le Petit hier.');
    expect(sortie, isNot(contains('Petit')));
  });
}

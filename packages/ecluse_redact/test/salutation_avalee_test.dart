import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-935 : derrière une puce, une virgule d'ouverture ou au pluriel, la
/// salutation partait encore dans le même masque que le prénom (50 / 50).
void main() {
  const prenoms = [
    'Julien', 'Sophie', 'Marc', 'Claire', 'Nadia', //
    'Thomas', 'Lucie', 'Paul', 'Emma', 'Karim',
  ];

  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  const formes = <String, (String, String)>{
    'puce': ('- Cher ', ','),
    'après « Oui, »': ('Oui, Cher ', ','),
    'pluriel': ('Chers ', ','),
    'capitales': ('COUCOU ', ' !'),
    'astérisque': ('* Hello ', ','),
  };

  for (final MapEntry(key: forme, value: (avant, apres)) in formes.entries) {
    test('$forme : la salutation reste lisible, le prénom est masqué',
        () async {
      for (final prenom in prenoms) {
        final nom = avant == 'COUCOU ' ? prenom.toUpperCase() : prenom;
        expect(await masque('$avant$nom$apres'), '$avant[NOM_1]$apres');
      }
    });
  }

  test('nom complet derrière la salutation : masqué en entier', () async {
    expect(await masque('- Chère Sophie Vasseur,'), '- Chère [NOM_1],');
  });

  test('« CHER », « RE » et un « Cher » au milieu restent masqués', () async {
    expect(await masque('CHER Julien,'), '[NOM_1],');
    expect(await masque('- CHER Marc'), '- [NOM_1]');
    expect(await masque('RE Sophie'), '[NOM_1]');
    expect(await masque('Oui, RE Paul'), 'Oui, [NOM_1]');
    expect(await masque('Dupont, Cher Julien'), 'Dupont, [NOM_1]');
    expect(await masque('Martin - Cher Paul'), '[NOM_1] - [NOM_2]');
  });

  test('« COUCOU » sans « ! » peut être un patronyme : masqué', () async {
    expect(await masque('COUCOU Julien'), '[NOM_1]');
  });
}

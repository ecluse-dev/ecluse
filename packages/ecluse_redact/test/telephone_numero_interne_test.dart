import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1670 : « poste 50268 », « DECT 54997 », « bip : 5327 » partaient en clair
/// (mesure P2-1659, 800 sur 800). Dans un établissement, un numéro interne
/// désigne une personne. Données synthétiques.
void main() {
  Future<List<String>> numeros(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return [
      for (final e in await Ecluse.detect(texte))
        if (e.type.name == 'telephone') e.value,
    ];
  }

  group('quatre ou cinq chiffres derrière le mot', () {
    const cas = {
      'Joindre au poste 50268.': ['50268'],
      'Sa ligne : poste 4891. DECT 54997.': ['4891', '54997'],
      'POSTE N° 4891': ['4891'],
      'Poste interne : 4891': ['4891'],
      'Appeler le DECT 78437.': ['78437'],
      'DECT infirmier : 4512': ['4512'],
      'DECT de garde 4512': ['4512'],
      'Bip 0666.': ['0666'],
      'bip : 5327.': ['5327'],
      'Biper le 5327.': ['5327'],
      'ext. 0653': ['0653'],
      'Ext : 0653': ['0653'],
      'Postes 4512 et 4513.': ['4512', '4513'],
      'DECT 4512/4513 ou 4514': ['4512', '4513', '4514'],
      'poste\u00A04891': ['4891'],
      'DECT\t4891': ['4891'],
      'Au poste 2027.': ['2027'],
    };
    for (final MapEntry(:key, :value) in cas.entries) {
      test(key, () async => expect(await numeros(key), value));
    }
  });

  group('derrière un numéro déjà masqué', () {
    for (final (texte, interne) in [
      ('Sa fille au 01 99 00 34 20 poste 7641.', '7641'),
      ('Portable 04 65 71 36 59 ext. 0653.', '0653'),
      ('Tél : 01 99 00 34 20 p. 7641.', '7641'),
      ('Tél : 01 99 00 34 20 (p. 7641)', '7641'),
      ('01 99 00 34 20, p.7641', '7641'),
    ]) {
      test(texte, () async {
        final lus = await numeros(texte);
        expect(lus, hasLength(2));
        expect(lus.last, interne);
      });
    }
  });

  group('rejets', () {
    for (final texte in [
      'Poste de garde n° 3',
      'Le poste de soins ferme à 18 h',
      'Un bip toutes les 5 secondes',
      'Un poste 2027 est à pourvoir.',
      'Un poste 4512 est à pourvoir.',
      'Fiche de poste 2026 à signer.',
      'Profil de poste 4512',
      'Voir le compost 4512.',
      'Voir p. 1204 du classeur.',
      'Poste 2500 € brut',
      'Poste 1500 heures',
      'poste 45123456',
      'DECT 123',
      'Prise de poste 07 h 30',
      'Poste\n\n4512',
    ]) {
      test(texte, () async => expect(await numeros(texte), isEmpty));
    }
  });
}

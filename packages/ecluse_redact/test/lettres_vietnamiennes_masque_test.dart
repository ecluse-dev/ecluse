import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-753 : les lettres vietnamiennes du Latin étendu B (ơ, ư, Ơ, Ư) et des
/// capitales du Latin étendu additionnel (Ạ, Ấ, Ệ…) coupaient un mot : dans
/// « Nguyễn Văn Hưng », « ưng » restait en clair derrière « [NOM_1] » (constat
/// de la mesure P2-746). Noms inventés. Chemin : `Ecluse.redact`.
void main() {
  // texte → fragments qui ne doivent plus apparaître dans le texte masqué.
  const masques = <String, List<String>>{
    'Patient : Nguyễn Văn Hưng, né le 03/04/1960.': ['Nguy', 'Hưng', 'ưng'],
    'Mme Trần Thị Thương est venue hier.': ['Trần', 'Thương', 'ương'],
    'Nom : Lương\nPrénom : Thị': ['Lương', 'ương'],
    'Dr Phạm Đức Mạnh, clinique Saint-Exupéry, 25000 Besançon.': [
      'Phạm',
      'Đức',
      'Mạnh',
    ],
    'Madame Ơn Trương voit le Dr Ưu Tâm.': ['Ơn', 'Trương', 'ương', 'Ưu'],
    'Monsieur Ạnh Ấn Nguyễn est sorti.': ['Ạnh', 'Ấn', 'Nguy'],
    'Mme Hương Nguyễn, 12 rue des Lilas, 39100 Dole.': ['Hương', 'Nguy'],
    'M. Đ. Nguyễn et Mme T. Lương sont venus.': ['Nguy', 'Lương', 'Đ.'],
    'Dr Ngô Quốc Hưng, Hôpital Nord, 75012 Paris.': ['Ngô', 'Quốc', 'ưng'],
    'Dr Đặng Hữu Lượng vient demain.': ['Đặng', 'ượng', 'Lượng'],
    'Né le 03/04/1960 : Mme Lê Thị Hương.': ['Hương', 'Thị', 'ương'],
  };
  masques.forEach((texte, fragments) {
    test('aucun fragment en clair : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      for (final f in fragments) {
        expect(r.maskedText, isNot(contains(f)), reason: r.maskedText);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  });

  // Aucun faux nom : des mots communs en minuscules avec ces lettres, et un
  // mot capitalisé ordinaire, restent intacts.
  const intacts = [
    'Le patient est venu, il a mal à la tête.',
    'Il mange du phở ce soir.',
  ];
  for (final texte in intacts) {
    test('aucun nom : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, texte, reason: r.maskedText);
    });
  }
}

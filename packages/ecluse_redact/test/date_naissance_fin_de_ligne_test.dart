import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Date de naissance en lettres coupée par UNE fin de ligne (P2-673, famille
/// F6 de P2-660) : cas typique d'un texte extrait d'un PDF ou recoupé à largeur
/// fixe (« 17 avril⏎1973 »). Avant, la date entière partait en clair. Une ligne
/// vide interrompt toujours la détection (limite inchangée). Tous les textes sont synthétiques.
const _positifs = <String, String>{
  'date de naissance : 17 avril\n1973,': '17 avril\n1973',
  'née le 3 mai\r\n1947 à Dole': '3 mai\r\n1947',
  'né le 17\navril 1973': '17\navril 1973',
  'DDN : 1er septembre \n 1977': '1er septembre \n 1977',
  'Date de naissance :\n28 août\n1980': '28 août\n1980',
  'né le 17\navril\n1973': '17\navril\n1973', // une coupure à chaque blanc
};

const _negatifs = <String>[
  'le 17 avril\n1973', // pas de contexte de naissance
  'né le 17 avril\n\n1973', // une ligne vide interrompt
];

void main() {
  for (final MapEntry(key: texte, value: date) in _positifs.entries) {
    test('détectée : ${texte.replaceAll('\n', '⏎')}', () async {
      final t = 'Patient $texte fin.';
      final es = await Ecluse.detect(t);
      final e = es.where((x) => x.type == EntityType.dateNaissance).toList();
      expect(e, hasLength(1), reason: 'non détectée');
      expect(e.single.value, date);
      final r = await Ecluse.redact(t);
      expect(r.maskedText, contains('[DATE_NAISSANCE_1]'));
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    });
  }

  for (final texte in _negatifs) {
    test('non détectée : ${texte.replaceAll('\n', '⏎')}', () async {
      final es = await Ecluse.detect('Patient $texte fin.');
      expect(es.where((x) => x.type == EntityType.dateNaissance), isEmpty);
    });
  }
}

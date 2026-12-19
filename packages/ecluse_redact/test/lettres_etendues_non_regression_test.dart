import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-753, reprise après le verdict de la sonde (décision 189) : élargir les
/// classes de lettres ne doit faire perdre aucun masquage que `main` avait.
/// Trois formes en régression : un nom à lettre étendue (œ, č, ł, ț, ơ, ễ…)
/// après « avec », « puis », « ensuite », « et », « ou » ; un prénom à capitale
/// étendue (Ș, Ş, Đ, Œ, Ơ) devant un nom suivi d'un verbe ; « Hưng » derrière
/// « dossier de ». Noms inventés. Chemin : `Ecluse.redact`.
void main() {
  // texte → fragments qui ne doivent plus apparaître dans le texte masqué.
  const masques = <String, List<String>>{
    'Elle est venue avec Lecœur.': ['Lec', 'œur'],
    'Elle est venue avec Trương.': ['Tr', 'ương'],
    'Elle est venue avec Kovač.': ['Kov', 'č'],
    'Elle est venue avec Dvořák.': ['Dv', 'řák'],
    'Elle est venue avec Wałęsik.': ['Wa', 'łęsik'],
    'Ensuite Ionuț a rappelé.': ['Ion', 'ț'],
    'Le groupe est parti, puis Nguyễn aussi.': ['Ngu', 'ễn'],
    'Il a déjeuné avec Zorglub Lecœur hier.': ['Zorglub', 'Lec', 'œur'],
    'Avec Mme Brisemotte et Lecœur.': ['Brisemotte', 'Lec', 'œur'],
    'Mme Sophie Lambert ou Kovač viendra.': ['Lambert', 'Kov', 'č'],
    'Mme Brisemotte et Zorglub Trương': ['Brisemotte', 'Zorglub', 'ương'],
    'Vu avec Kovač et Sophie Lambert, tél 06 12 34 56 78.': [
      'Kov',
      'Lambert',
    ],
    'Ștefan Ferrandou a confirmé son rendez-vous.': ['Ferrandou'],
    'Şerif Ferrandou a été vu ce matin, 39100 Dole.': ['Ferrandou'],
    'Hier Ștefan Ferrandou est venu.': ['Ferrandou'],
    'Đức Ferrandou et Quenelle ont appelé.': ['Ferrandou', 'Quenelle'],
    'Œlie FERRANDOU a appelé.': ['FERRANDOU'],
    'Ơn Ferrandou a confirmé son rendez-vous.': ['Ferrandou'],
    'À la demande de Paul Lecœur QUENELLE a été reçue ce matin.': [
      'Paul',
      'Lec',
      'QUENELLE',
    ],
    'À la demande de Hưng Lương QUENELLE a été reçue ce matin.': [
      'Hưng',
      'ưng',
      'Lương',
      'QUENELLE',
    ],
    'Dossier de Hưng, à relancer.': ['Hư', 'ưng'],
    'Dossier de Ionuț, à relancer.': ['Ion', 'ț'],
    'Entretien avec Hưng LE QUENELLE, 39100 Dole.': ['Hư', 'ưng'],
    'Entretien avec Kovač LE QUENELLE, 39100 Dole.': ['Kov', 'č'],
  };
  masques.forEach((texte, fragments) {
    test('aucun fragment en clair : $texte', () async {
      final r = await Ecluse.redact(texte);
      for (final f in fragments) {
        expect(r.maskedText, isNot(contains(f)), reason: r.maskedText);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  });
}

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Patronyme seul sujet d'un passé composé (P2-613, décision 132 du
/// mainteneur). Mesures de #997 (« Nom a demandé… ») et #1004 (« …a dit que
/// Nom a refusé », « Le Dr A, Nom a refusé ») : 100 % en clair sur `main`, par
/// `Ecluse.redact` sans option. La règle P2-220 ne connaissait que « a
/// confirmé » ; elle s'étend à « a » + participe passé.
///
/// Noms inventés, absents du gazetteer des prénoms et des communes : seule la
/// tournure peut les faire détecter. Un texte qui ne contient aucune donnée
/// réelle.
void main() {
  const masques = <String, String>{
    // Forme `a_demande` (#997).
    'Un colis est arrivé. Quenelle a demandé un rendez-vous mardi.': 'Quenelle',
    'Un colis est arrivé. Brisemotte a refusé le transfert.': 'Brisemotte',
    'Compte rendu : Quenelle a appelé le service hier.': 'Quenelle',
    'Quenelle a été hospitalisé jeudi.': 'Quenelle',
    // Participes irréguliers courants.
    'Un colis est arrivé. Quenelle a dit non.': 'Quenelle',
    'Un colis est arrivé. Quenelle a pris son traitement.': 'Quenelle',
    'Un colis est arrivé. Quenelle a eu un malaise.': 'Quenelle',
    // Forme `que_nom` (#1004) : le nom derrière « que ».
    'Le Dr Haddad a dit que Quenelle a refusé le rendez-vous mardi.':
        'Quenelle',
    'Mme Haddad pense que Brisemotte a oublié le rendez-vous.': 'Brisemotte',
    // Forme `apres_virgule` (#1004) : le nom derrière un nom masqué.
    'Le Dr Haddad, Quenelle a refusé le rendez-vous mardi.': 'Quenelle',
    // Particule en minuscule devant le nom : seul le nom est masqué.
    'Le chef de Quenelle a demandé un rendez-vous.': 'Quenelle',
  };
  for (final MapEntry(key: texte, value: reste) in masques.entries) {
    test('masqué : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(reste)), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // Les mots que la règle ne doit pas lire comme un nom : minuscule, pronom,
  // rôle, article capitalisé, structure à deux mots capitalisés, organisme.
  // Le verbe, lui, ne doit jamais être masqué (exigence du 20 novembre).
  const clairs = <String, String>{
    'Un colis est arrivé. Le service a demandé un rendez-vous.': 'service',
    'Un colis est arrivé. Il a demandé un rendez-vous.': 'Il',
    'Un colis est arrivé. Elle a refusé le transfert.': 'Elle',
    'Un colis est arrivé. Madame a demandé un rendez-vous.': 'Madame',
    'Un colis est arrivé. La Mairie a demandé un rendez-vous.': 'Mairie',
    'Un colis est arrivé. Service Qualité a demandé un rendez-vous.': 'Qualité',
    'Un colis est arrivé. France Travail a demandé un rendez-vous.':
        'France Travail',
    'Un colis est arrivé. Cela a demandé du temps.': 'Cela',
    // Garde « mot capitalisé devant » : la particule ne la contourne pas.
    'Compte rendu : Restos du Cœur a demandé un rendez-vous.': 'Cœur',
    'Madame le Maire a été informée.': 'le Maire',
    'Le dossier de ARS a été transmis hier.': 'ARS',
  };
  for (final MapEntry(key: texte, value: reste) in clairs.entries) {
    test('en clair : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains(reste), reason: r.maskedText);
    });
  }

  test('la particule reste lisible devant le nom masqué', () async {
    final r =
        await Ecluse.redact('Le chef de Quenelle a demandé un rendez-vous.');
    expect(r.maskedText, contains('chef de [NOM_1] a demandé'));
  });

  test('le verbe reste lisible', () async {
    final r = await Ecluse.redact(
        'Un colis est arrivé. Quenelle a demandé un rendez-vous mardi.');
    expect(r.maskedText, contains('a demandé un rendez-vous mardi'));
  });
}

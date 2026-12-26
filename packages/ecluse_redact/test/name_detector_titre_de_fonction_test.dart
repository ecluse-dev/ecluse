import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1238 : « Mme la Présidente X », « M. le Bâtonnier X ». Noms inventés.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  test('le nom derrière civilité et titre est masqué, le titre reste',
      () async {
    const cas = {
      'Mme la Présidente Quorvaux siège.': 'Mme la Présidente',
      'M. le Président Drouvier siège.': 'M. le Président',
      'M. le Bâtonnier Stelmont écrit.': 'M. le Bâtonnier',
      'Mme la Bâtonnière Vaurelec écrit.': 'Mme la Bâtonnière',
      'M. le Vice-Président Quorvaux siège.': 'M. le Vice-Président',
      'Mme la Juge Vaurelec statue.': 'Mme la Juge',
      'M. le Préfet Drouvier arrive.': 'M. le Préfet',
      'M. le Doyen Stelmont préside.': 'M. le Doyen',
      'M. le Conseiller rapporteur Stelmont conclut.':
          'M. le Conseiller rapporteur',
    };
    for (final MapEntry(key: texte, value: tete) in cas.entries) {
      final sortie = await masque(texte);
      expect(sortie, startsWith('$tete [NOM_1] '), reason: texte);
    }
  });

  test('deux noms inventés, 200 phrases : aucun en clair', () async {
    const debuts = ['Quor', 'Drou', 'Stel', 'Vaur', 'Bran'];
    const fins = [
      'vaux',
      'vier',
      'mont',
      'elec',
      'andin',
      'isson',
      'ugue',
      'ezan'
    ];
    const titres = [
      'M. le Président', 'Mme la Présidente', 'M. le Bâtonnier',
      'Madame la Procureure', 'Monsieur le Maire' //
    ];
    var clair = 0;
    for (final d in debuts) {
      for (final f in fins) {
        for (final titre in titres) {
          if ((await masque('Vu $titre $d$f ce matin.')).contains('$d$f')) {
            clair++;
          }
        }
      }
    }
    expect(clair, 0);
  });

  test('le nom est repris dans la suite du texte', () async {
    final sortie = await masque(
        'M. le Bâtonnier Stelmont écrit. Stelmont rappellera demain.');
    expect(sortie, isNot(contains('Stelmont')));
  });

  test('« Premier Président X » : le nom ne part plus', () async {
    // « Premier » était déjà lu comme un nom : seul X compte ici.
    expect(await masque('M. le Premier Président Drouvier siège.'),
        isNot(contains('Drouvier')));
  });

  test('« M. l’Avocat général X » : le nom ne part plus', () async {
    // « M. l’Avocat » était déjà lu comme un nom : seul X compte ici.
    expect(await masque('M. l’Avocat général Drouvier conclut.'),
        isNot(contains('Drouvier')));
  });

  test('ce qui suit un titre sans être un nom reste lisible', () async {
    for (final texte in const [
      'M. le Président de la Commission siège.',
      'M. le Bâtonnier de l’Ordre écrit.',
      'Mme la Présidente du Tribunal judiciaire statue.',
      'M. le Procureur Général requiert.',
      'M. le Procureur Adjoint requiert.',
      'Madame la Présidente, je vous prie.',
      'M. le Président Directeur Général signe.',
      'M. le Président Rapporteur conclut.',
      'Mme la Directrice Des Soins signe.',
      'Mme la Députée Européenne intervient.',
      'M. le Ministre Délégué arrive.',
      'M. le Juge Aux Affaires Familiales statue.',
      'M. le Préfet Maritime arrive.',
      'M. le Conseiller Municipal Délégué vote.',
      'La Présidente Ouvre la séance.',
    ]) {
      expect(await masque(texte), texte, reason: texte);
    }
  });
}

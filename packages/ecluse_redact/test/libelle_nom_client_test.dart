import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1211 (décision 313) : « Nom client : Garage Quorvaux » ne laisse plus le
/// nom en clair. Textes inventés.
void main() {
  const metiers = [
    'Menuiserie', 'Garage', 'Boulangerie', 'Pharmacie', 'Boucherie', //
    'Ambulances', 'Transports', 'Entreprise', 'Société', 'Blanchisserie', //
    'Plomberie', 'Carrosserie', 'Électricité', 'Peinture', 'Maçonnerie', //
    'Imprimerie', 'Librairie', 'Fleuriste', 'Traiteur', 'Laboratoire', //
    'Cabinet', 'Agence', 'Maison', 'Atelier', 'Ferme', 'Domaine', 'Hôtel', //
    'Restaurant', 'Charpente', 'Serrurerie', 'Toiture', 'Paysages', //
    'Jardinerie', 'Optique', 'Coiffure', 'Taxi', 'Auto-école', 'Scierie', //
    'Fromagerie', 'Coopérative', 'Ets', 'SARL', 'SAS', 'EURL', 'Clinique',
  ];
  const noms = [
    'Quorvaux', 'Zelmart', 'Brevonnier', 'Kalmondy', 'Tarvesque', //
    'Orlimbert', 'Vasquenard', 'Melgorin', 'Draventi', 'Pelchoux', //
    'Aubrecourt', 'Fenwarol', 'Grimaudet', 'Ysolanne', 'Norvegeau', //
    'Haltimbre', 'Rocquevin', 'Sivardel', 'Ulmenot', 'Cazoran',
  ];

  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  test('45 mots de métier et 20 noms : le nom n’est jamais en clair', () async {
    var clairs = 0;
    for (var i = 0; i < metiers.length; i++) {
      for (var j = 0; j < noms.length; j++) {
        final sortie = await masque('Nom client : ${metiers[i]} ${noms[j]}');
        if (sortie.contains(noms[j])) clairs++;
      }
    }
    expect(clairs, 0);
  });

  test('autres écritures du libellé', () async {
    for (final texte in const [
      'Nom du client : Menuiserie Quorvaux',
      'NOM CLIENT : MENUISERIE QUORVAUX',
      '{"nom_client": "Menuiserie Quorvaux"}',
      'nomClient="Garage Quorvaux"',
      'Nom client : Quorvaux',
      'Nom client : Marie Quorvaux',
    ]) {
      expect((await masque(texte)).toUpperCase(), isNot(contains('QUORVAUX')),
          reason: texte);
    }
  });

  test('une valeur faite seulement de noms de choses reste lisible', () async {
    // « client » seul peut être masqué à côté (défaut antérieur, hors fiche) :
    // seule la valeur est jugée ici.
    for (final valeur in const [
      'Service Comptabilité',
      'Pharmacie',
      'non renseigné',
      'Garage',
    ]) {
      expect(await masque('Nom client : $valeur'), endsWith(' : $valeur'),
          reason: valeur);
    }
  });
}

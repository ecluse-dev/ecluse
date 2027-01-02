import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1905 : « Taxi Zelgof », « Pharmacie Zelgof » sortaient en clair
/// (199 noms inventés sur 200, `agent/specs/P2-1886.md`). Noms inventés.
const _tetes = [
  'Taxi', 'Taxis', 'Ambulances', 'Pharmacie', 'Cabinet', 'Garage', //
  'Boulangerie', 'Boucherie', 'Transports', 'Laboratoire', 'Optique',
  'Menuiserie', 'Plomberie', 'Pompes funèbres',
];

const _formes = [
  '{T} {N}',
  'Appeler {T} {N} demain matin.',
  'Rendez-vous à la {t} {N} jeudi.',
  'Transport réservé : {T} {N}, départ 9 h.',
];

const _radicaux = [
  'Zelg', 'Balz', 'Taln', 'Quorv', 'Vorl', 'Brir', 'Ostr', 'Dorv', 'Telm', //
  'Kerv',
];
const _finales = [
  'of', 'uc', 'edon', 'aux', 'inet', 'usset', 'elin', 'ik', 'ard', 'adec', //
  'ak', 'ier', 'ot', 'ais', 'oux', 'an', 'ec', 'in', 'el', 'um',
];

/// Écrits **avant** la règle : une tête suivie d'un mot qui ne nomme personne.
/// Qualificatifs d'enseigne, états d'un rendez-vous, moments, lieux, saints.
const _pieges = [
  'Taxi Conventionné', 'Taxi Médicalisé', 'Taxi Confirmé', 'Taxi Annulé', //
  'Taxi Retour', 'Taxi Aller', 'Taxi Réservé', 'Taxi Prévu', 'Taxi Dole',
  'Taxis Parisiens', 'Taxis Agréés', 'Ambulances Privées',
  'Ambulances Saint-Michel', 'Ambulances Réunies', 'Ambulances Jurassiennes',
  'Pharmacie Centrale', 'Pharmacie Mutualiste', 'Pharmacie Hospitalière',
  'Pharmacie Principale', 'Pharmacie Vétérinaire', 'Pharmacie Ouverte',
  'Pharmacie Intérieure', 'Pharmacie Sainte-Anne', 'Pharmacie Livraison',
  'Cabinet Médical', 'Cabinet Paramédical', 'Cabinet Libéral',
  'Cabinet Infirmier', 'Cabinet Dentaire', 'Cabinet Conseil',
  'Cabinet Comptable', 'Cabinet Ministériel', 'Cabinet Radiologie',
  'Cabinet Secondaire', 'Garage Municipal', 'Garage Vélos', 'Garage Fermé',
  'Boulangerie Artisanale', 'Boulangerie Bio', 'Boulangerie Fermée',
  'Boucherie Chevaline', 'Boucherie Halal', 'Transports Sanitaires',
  'Transports Scolaires', 'Transports Adaptés', 'Transports Lundi',
  'Laboratoire Central', 'Laboratoire Départemental', 'Laboratoire Analyses',
  'Optique Mutualiste', 'Optique Fermée', 'Menuiserie Générale',
  'Plomberie Chauffage', 'Pompes funèbres Générales',
  'Pompes funèbres Marbrerie', 'Cabinet Mardi', 'Pharmacie Mars',
  'Pharmacie Besançon', 'Garage Nord', 'Taxi Ok',
];

Future<String> _lu(String texte, [Dossier? dossier]) async =>
    (await Ecluse.redact(texte, dossier: dossier)).maskedText;

void main() {
  test('0 nom inventé en clair sur 200, quatre formes, pièce suivante comprise',
      () async {
    final noms = [
      for (final r in _radicaux)
        for (final f in _finales) '$r$f',
    ];
    final enClair = <String>[];
    final perdus = <String>[];
    for (var i = 0; i < noms.length; i++) {
      final tete = _tetes[i % _tetes.length];
      final texte = _formes[(i ~/ _tetes.length + i) % _formes.length]
          .replaceFirst('{T}', tete)
          .replaceFirst('{t}', tete.toLowerCase())
          .replaceFirst('{N}', noms[i]);
      final dossier = Dossier();
      final un = await _lu(texte, dossier);
      final deux = await _lu('${noms[i]} rappelle.', dossier);
      if (un.contains(noms[i]) || deux.contains(noms[i])) enClair.add(texte);
      // La tête reste lisible.
      if (!un.toLowerCase().contains(tete.toLowerCase())) perdus.add(texte);
    }
    expect(enClair, isEmpty);
    expect(perdus, isEmpty);
  });

  test('les pièges écrits avant la règle restent lisibles', () async {
    final masques = <String>[];
    for (final p in _pieges) {
      for (final texte in ['Appeler $p demain.', p]) {
        if (await _lu(texte) != texte) masques.add(texte);
      }
    }
    // La fiche admet 10 % de pièges au plus.
    expect(masques, isEmpty);
  });

  test('coût connu : un patronyme homonyme d’une commune reste lisible',
      () async {
    expect(await _lu('Taxi Balzac'), 'Taxi Balzac');
    expect(await _lu('Taxi Vorly'), 'Taxi Vorly');
  });

  // Arbitrage du pilote sur la sonde de #2603 : un test par mot.
  for (final ligne in [
    'Taxi Montant : 45 euros', 'Pharmacie Départ : 8h30',
    'Garage Total : 12', //
    'Pharmacie Solde : 30 euros', 'Garage Tarif : 22 euros',
    'Cabinet Devis : 120 euros', 'Taxi Retour : 18h', 'Taxi Arrivée : 9h',
    'Garage Facture : 12', 'Optique Départ 8h30', 'Taxi Montant 45 euros',
    'Taxi Retour 18h', 'Taxi Arrivée 9h', 'Pharmacie Total 12,50',
    'Pharmacie Solde 30', 'Garage Tarif 22', 'Garage Devis 300 euros',
    'Garage Facture 12',
    // Tout mot suivi de deux-points et d'une donnée.
    'Garage Kilométrage : 45000', 'Optique Monture : métal',
  ]) {
    test('reste lisible, sans rien apprendre : $ligne', () async {
      final dossier = Dossier();
      expect(await _lu(ligne, dossier), ligne);
      final suite = '${ligne.split(' ')[1]} à revoir.';
      expect(await _lu(suite, dossier), suite);
    });
  }

  test('coût connu : le nom suivi de deux-points et d’une donnée reste lisible',
      () async {
    expect(await _lu('Taxi Zelgof : fermé.'), 'Taxi Zelgof : fermé.');
    expect(await _lu('Taxi Zelgof :'), isNot(contains('Zelgof')));
  });

  test('particule, nom composé, prénom devant le nom', () async {
    expect(await _lu('Taxi Le Zelgof demain.'), 'Taxi [NOM_1] demain.');
    expect(await _lu('Cabinet Zelgof-Vorzec fermé.'), 'Cabinet [NOM_1] fermé.');
    expect(await _lu('Garage Paul Zelgof ouvert.'), isNot(contains('Zelgof')));
  });
}

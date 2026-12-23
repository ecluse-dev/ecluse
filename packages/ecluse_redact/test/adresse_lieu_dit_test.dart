import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-943 : lieu-dit, hameau et bâtiment d'une résidence restaient lisibles.
/// La règle exige une **ancre** d'adresse (étiquette, code postal, voie ou
/// grande commune, sur la ligne ou la suivante). 200 cas par forme, témoins de
/// 40 lignes par famille. Données synthétiques.

const _lieux = [
  'Les Vauges', 'la Roche Brune', 'La Grange Neuve', 'des Fontenelles', //
  'du Pré Galant', 'Les Essarts', 'la Combe Noire', 'Belle Aubrette',
  'les Quatre Vents', 'Champ Rougeot',
];
const _communes = ['Vesoul', 'Lure', 'Dole', 'Besançon', 'Belfort'];

/// Forme → (texte à partir du lieu et de la commune, partie à masquer).
final _formes = <String, (String Function(String, String), String)>{
  'lieu-dit puis code postal': ((l, c) => 'Lieu-dit $l, 70000 $c', 'lieu'),
  'lieu-dit, code postal à la ligne': (
    (l, c) => 'Lieu-dit $l\n70000 $c',
    'lieu'
  ),
  'étiquette, sans code postal': ((l, c) => 'Adresse : Lieu-dit $l', 'lieu'),
  'hameau et grande commune': ((l, c) => 'Domicile : hameau $l, $c', 'lieu'),
  'habite au lieu-dit': ((l, c) => 'Il habite au lieu-dit $l à $c.', 'lieu'),
  'hameau puis grande commune': ((l, c) => 'Hameau $l, $c', 'lieu'),
  'bâtiment d’une résidence': (
    (l, c) => 'Résidence Les Tilleuls, bât. C, 70000 $c',
    'bât. C'
  ),
  'bâtiment, code postal à la ligne': (
    (l, c) => 'Résidence Les Tilleuls, bâtiment B2\n70000 $c',
    'bâtiment B2'
  ),
};

Future<String> _masque(String t) async {
  final r = await Ecluse.redact(t);
  expect(Ecluse.restore(r.maskedText, r.mapping), t);
  return r.maskedText;
}

void main() {
  for (final f in _formes.entries) {
    test('200 « ${f.key} » : aucune en clair', () async {
      final fuites = <String>[];
      for (var i = 0; i < 200; i++) {
        final lieu = _lieux[i % _lieux.length];
        final (texte, partie) = f.value;
        final t = texte(lieu, _communes[(i ~/ 10) % _communes.length]);
        final m = await _masque(t);
        final cherche = partie == 'lieu' ? lieu.split(' ').last : partie;
        if (m.contains(cherche)) fuites.add('$t => $m');
      }
      expect(fuites, isEmpty, reason: '${fuites.length} / 200');
    });
  }

  const temoins = <String, List<String>>{
    'rubrique vide': [
      'Lieu-dit : Néant',
      'Lieu-dit : Aucun',
      'Hameau : RAS',
      'Lieu-dit : Non renseigné',
      'Adresse : lieu-dit inconnu',
    ],
    'capitales sans adresse': [
      'HAMEAU FERMÉ POUR TRAVAUX',
      'LIEU-DIT À PRÉCISER PAR LA FAMILLE',
      'BÂTIMENT C FERMÉ CE SOIR',
      'HAMEAU : ACCÈS INTERDIT',
    ],
    'prose sans ancre': [
      'Le hameau Nouvelle Génération ouvre ses portes.',
      'La sortie au Hameau Gourmand est prévue jeudi.',
      'Atelier au lieu-dit habituel avec les résidents.',
      'Le spectacle Le Hameau Enchanté a plu.',
    ],
    'bâtiment sans adresse': [
      'Réunion bâtiment C à 14 h.',
      'Chambre 12, bât. B, deuxième étage.',
      'Le bâtiment A est en travaux.',
      'Transfert du bât. C vers le bât. D.',
    ],
  };
  for (final f in temoins.entries) {
    test('témoin « ${f.key} » : au plus 4 / 40', () async {
      final masques = <String>[];
      for (var i = 0; i < 40; i++) {
        final t = f.value[i % f.value.length];
        final m = await _masque(t);
        if (m.contains('[ADRESSE_')) masques.add('$t => $m');
      }
      expect(masques.length, lessThanOrEqualTo(4), reason: '$masques');
    });
  }
}

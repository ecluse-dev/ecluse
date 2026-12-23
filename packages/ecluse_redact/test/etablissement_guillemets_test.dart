/// P2-950 : un établissement dont le nom est entre guillemets (« Ehpad
/// « Les X » ») restait en clair. Noms fabriqués, aucune donnée réelle.
///
/// Les témoins ci-dessous ont été écrits AVANT la règle : des guillemets qui
/// suivent un type d'établissement sans nommer un établissement.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const _noms = [
  'Les Tilleuls', 'La Roselière', 'Le Clos des Pins', "L'Oustal", 'L’Albaron',
  'Les Trois Fontaines', 'Bellevue', 'Beau Séjour', 'Saint-Ferjeux',
  'Vaurimont', 'Les Jardins de Talignac', 'La Maison d’Ornancey', 'Les Cèdres',
  'Le Grand Chêne', 'Les Hirondelles', 'La Source', 'Brelogne', 'Mon Repos',
  'les Glycines', 'la Clairière', //
];

const _guillemets = [
  ['« ', ' »'], ['«', '»'], ['«\u00A0', '\u00A0»'], ['«\u202F', '\u202F»'],
  ['"', '"'], ['“', '”'], ['" ', ' "'], ['“ ', ' ”'], //
];

const _types = {
  'Ehpad': 'Elle vit à l’Ehpad {N} depuis mars.',
  'CCAS': 'Dossier transmis au CCAS {N} hier.',
  'C.H.': 'Sortie du C.H. {N} mardi.',
  'Association': 'Suivi par l’Association {N} depuis un an.',
  'unité': 'Transfert vers l’unité {N} ce matin.',
  'pharmacie': 'Traitement livré par la pharmacie {N} hier.',
};

const _phrases = [
  'Il entre à l’Ehpad {N} lundi.',
  'Le CCAS {N} a répondu.',
  'Vu au C.H. {N} hier.',
  'Une association {N} intervient.',
  'Elle reste en unité {N} ce soir.',
  'La pharmacie {N} est fermée.',
];

/// Quarante phrases par famille : six types croisés avec sept termes.
List<String> _famille(List<String> termes) => [
      for (var i = 0; i < 40; i++)
        _phrases[i % 6].replaceFirst('{N}', '« ${termes[i % 7]} »'),
    ];

final _temoins = {
  'minuscules': _famille([
    'fermée', 'de garde', 'loi 1901', 'à domicile', 'pour adultes',
    'très calme', 'sans médecin', //
  ]),
  'catégories': _famille([
    'Alzheimer', 'Protégée', 'Gériatrie', 'Hospitalière', 'Temporaire',
    'Municipale', 'Jour', //
  ]),
  'rôles et moments': _famille([
    'La Direction', 'Les Familles', 'Les Résidents', 'Le Matin', 'Le Bureau',
    'L’Équipe', 'Les Bénévoles', //
  ]),
  'documents': _famille([
    'Compte rendu', 'Rapport annuel', 'Projet de soins', 'Note de service',
    'Bilan', 'Règlement intérieur', 'Livret d’accueil', //
  ]),
};

Future<bool> _toutCouvert(String texte, String nom) async {
  final r = await Ecluse.redact(texte);
  final debut = texte.indexOf(nom);
  for (var k = debut; k < debut + nom.length; k++) {
    if (RegExp(r'\p{L}', unicode: true).hasMatch(texte[k]) &&
        !r.entities.any((e) => e.start <= k && k < e.end)) {
      return false;
    }
  }
  return Ecluse.restore(r.maskedText, r.mapping) == texte;
}

void main() {
  group('le nom entre guillemets est masqué', () {
    for (final type in _types.entries) {
      test(type.key, () async {
        final enClair = <int>[];
        var i = 0;
        for (final nom in _noms) {
          for (final g in _guillemets) {
            final texte = type.value.replaceFirst('{N}', '${g[0]}$nom${g[1]}');
            if (!await _toutCouvert(texte, nom)) enClair.add(i);
            i++;
          }
        }
        // Des numéros de cas, jamais un texte.
        expect(enClair, isEmpty);
      });
    }
  });

  group('témoins : au plus 4 sur 40 par famille', () {
    for (final famille in _temoins.entries) {
      test(famille.key, () async {
        final masques = <int>[];
        for (var i = 0; i < famille.value.length; i++) {
          final r = await Ecluse.redact(famille.value[i]);
          if (r.maskedText != famille.value[i]) masques.add(i);
        }
        expect(masques.length, lessThanOrEqualTo(4), reason: '$masques');
      });
    }
  });

  test('un guillemet non fermé ou une autre ligne ne sont pas lus', () async {
    for (final texte in [
      'Au CCAS « Vaurimont\nSuite demain.',
      'La pharmacie «\nVaurimont » livre.',
    ]) {
      final r = await Ecluse.redact(texte);
      expect(
          r.entities.where((e) => e.start == texte.indexOf('CCAS')), isEmpty);
    }
  });
}

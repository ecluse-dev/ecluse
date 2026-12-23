import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1020 : derrière « lieu-dit » ou « hameau », une rubrique vide, une
/// étiquette de formulaire, un jour ou un mois ne nomment pas un lieu, et
/// « 1 place », « 2 cours », « 1 passage » ne sont pas des voies. Familles de la
/// sonde de #1540 ; textes inventés.
void main() {
  const mots = ['lieu-dit', 'Lieu-dit', 'Hameau', 'hameau :', 'LIEU-DIT'];

  /// Vrai si le mot-clé, quelle que soit sa casse, a été masqué.
  bool masque(String texte, String mot) {
    final sansDeuxPoints = mot.replaceAll(' :', '');
    var reste = texte;
    final entites = const AdresseDetector().detect(texte);
    for (final e in entites.reversed) {
      reste = reste.replaceRange(e.start, e.end, '¤');
    }
    return !reste.contains(sansDeuxPoints);
  }

  void famille(String nom, List<String Function(String)> formes) {
    test('$nom : au plus 10 % de mots-clés masqués', () {
      var total = 0;
      final masques = <String>[];
      for (final mot in mots) {
        for (final forme in formes) {
          total++;
          final texte = forme(mot);
          if (masque(texte, mot)) masques.add(texte);
        }
      }
      expect(total, greaterThanOrEqualTo(20));
      expect(masques.length * 10, lessThanOrEqualTo(total),
          reason: masques.join(' | '));
    });
  }

  famille('rubrique vide', [
    for (final v in [
      'Sans objet',
      'Idem',
      'Voir ci-dessus',
      'Voir courrier',
      'À préciser',
      'A compléter',
      'Ne sait pas',
      'Pas renseigné',
      'Non renseignée',
      'SANS OBJET',
    ]) ...[
      (m) => '$m $v\n70000 Vesoul',
      (m) => 'Adresse : $m $v',
    ]
  ]);

  famille('étiquette de formulaire', [
    for (final v in [
      'Commune : Vesoul',
      'Code postal : 70000',
      'Tél 06 39 98 14 27',
      'Téléphone : néant',
      'Nom :',
      'Née le 3 mai 1941',
      'Prénom : Zélie',
    ]) ...[
      (m) => 'Adresse : $m $v',
      (m) => '$m $v\n70000 Vesoul',
    ]
  ]);

  famille('jour ou mois', [
    for (final v in [
      'Lundi', 'Mardi', 'Jeudi', 'Samedi', 'Dimanche', //
      'Janvier', 'Mars', 'Mai', 'Août', 'Décembre',
    ]) ...[
      (m) => 'Sortie au $m $v, inscription au 3 rue des Lilas',
      (m) => 'Adresse : $m $v',
    ]
  ]);

  famille('quantité suivie d\'un mot qui est aussi un type de voie', [
    for (final suite in [
      'jeudi : 1 place restante.',
      ': 2 cours de gym par semaine.',
      '\n1 passage infirmier à prévoir.',
      ', 3 places et 2 passages prévus, 1 cours annulé.',
      ': encore 12 place disponible.',
    ])
      (m) => 'Sortie au $m Gourmand $suite',
  ]);

  test('un vrai nom de lieu reste masqué', () {
    for (final texte in [
      'lieu-dit Sans Souci\n70000 Vesoul',
      'lieu-dit Le Pas\n70000 Vesoul',
      'lieu-dit Le Mai\n70000 Vesoul',
      'Hameau de la Commune Libre, 70000 Vesoul',
      'lieu-dit Mars Fontaine\n70000 Vesoul',
      'lieu-dit Gourmand, 12 place du Marché',
      'lieu-dit Gourmand, 12 place de la Mairie',
      'lieu-dit Gourmand\n2 cours Zelvin',
      'Adresse : lieu-dit Vauges',
    ]) {
      expect(masque(texte, texte.startsWith('Hameau') ? 'Hameau' : 'lieu-dit'),
          isTrue,
          reason: texte);
    }
  });
}

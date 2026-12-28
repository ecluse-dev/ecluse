import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1609 : « S. Quorvaux, T. Zelgof » ne fait pas une liste lettrée.
/// Personnes inventées, faites de syllabes.
const _debuts = ['Zel', 'Quor', 'Brav', 'Mirg', 'Dorv', 'Trus', 'Vaul', 'Pern'];
const _milieux = ['a', 'i', 'o', 'u', 'e'];
const _fins = ['gof', 'vaux', 'lin', 'mard', 'chot'];
String _nom(int i) =>
    '${_debuts[i % 8]}${_milieux[(i ~/ 8) % 5]}${_fins[(i ~/ 40) % 5]}';

/// Mots ordinaires des listes lettrées, écrits avant tout essai de la règle.
const _mots = [
  'Accueil', 'Activités', 'Admission', 'Alimentation', 'Animation', //
  'Appareillage', 'Archives', 'Astreintes', 'Audit', 'Bientraitance',
  'Blanchisserie', 'Budget', 'Cadre', 'Calendrier', 'Chutes', 'Circuit',
  'Collation', 'Commandes', 'Communication', 'Conclusion', 'Congés',
  'Contention', 'Contexte', 'Continence', 'Convention', 'Coordination',
  'Courrier', 'Décisions', 'Dénutrition', 'Devis', 'Diététique', 'Directives',
  'Douleur', 'Effectifs', 'Ergothérapie', 'Escarres', 'Évaluation', 'Familles',
  'Finances', 'Formation', 'Gouvernance', 'Horaires', 'Hydratation',
  'Hygiène', 'Incidents', 'Informatique', 'Inventaire', 'Isolement',
  'Kinésithérapie', 'Lingerie', 'Literie', 'Logistique', 'Maintenance',
  'Matériel', 'Médicaments', 'Mobilier', 'Mobilité', 'Nutrition', 'Objectifs',
  'Organisation', 'Orthophonie', 'Pansements', 'Parcours', 'Partenaires',
  'Pharmacie', 'Plannings', 'Prévention', 'Protocoles', 'Qualité',
  'Questions', 'Recrutement', 'Rééducation', 'Règlement', 'Repas',
  'Réunions', 'Sécurité', 'Signalements', 'Sommeil', 'Stagiaires',
  'Stérilisation', 'Stocks', 'Surveillance', 'Synthèse', 'Téléphonie',
  'Toilette', 'Traçabilité', 'Traitements', 'Transmissions', 'Transports',
  'Travaux', 'Urgences', 'Vaccination', 'Véhicules', 'Ventilation', 'Visites',
  'Vigilance', 'Restauration', 'Animaux', 'Jardin',
];

/// Cent listes de deux ou trois rubriques lettrées, qui commencent à « A. ».
/// Une suite qui commence plus loin, de mots absents du vocabulaire courant,
/// est lue comme des signataires (voir `LIMITES.md`).
List<String> _listes() {
  const lettres = 'ABC';
  const separateurs = [', ', ' / ', ' — ', ' ; '];
  return List.generate(100, (n) {
    const debut = 0;
    final taille = n.isEven ? 2 : 3;
    return [
      for (var k = 0; k < taille; k++)
        '${lettres[debut + k]}. ${_mots[(n + k * 37) % _mots.length]}',
    ].join(separateurs[n % 4]);
  });
}

bool _enClair(String masque, String nom) =>
    RegExp('(?<![\\p{L}])$nom(?![\\p{L}])', unicode: true).hasMatch(masque);

Future<String> _masque(String texte) async =>
    (await Ecluse.redact(texte)).maskedText;

void main() {
  test('deux signataires aux initiales qui se suivent : masqués', () async {
    const lettres = 'BCDEFGHIJKLMNOPRSTV';
    var fuites = 0;
    for (var n = 0; n < 100; n++) {
      final i = n % (lettres.length - 1);
      final a = _nom(n), b = _nom(n + 67);
      final texte = '${lettres[i]}. $a, '
          '${String.fromCharCode(lettres.codeUnitAt(i) + 1)}. $b';
      final masque = await _masque(texte);
      if (_enClair(masque, a) || _enClair(masque, b)) fuites++;
    }
    expect(fuites, 0);
  });

  test('cent listes lettrées de mots courants : inchangées', () async {
    final listes = [..._listes(), 'A. Budget, B. Travaux'];
    final touchees = <String>[];
    for (final liste in listes) {
      final masque = await _masque(liste);
      if (masque != liste) touchees.add('$liste => $masque');
    }
    expect(touchees, isEmpty);
  });

  test('jours, mois, germes et communes après « A. » : inchangés', () async {
    const listes = [
      'C. Lundi, D. Mardi',
      'B. Mars, C. Avril',
      'C. Proteus, D. Candida',
      'D. Montbéliard / E. Pontarlier',
    ];
    for (final liste in listes) {
      expect(await _masque(liste), liste);
    }
  });

  test('un seul patronyme qui est aussi une commune : masqués', () async {
    final masque = await _masque('S. Roux, T. Zelagof');
    expect(_enClair(masque, 'Roux') || _enClair(masque, 'Zelagof'), isFalse);
  });

  test('suite qui commence à « A. » : lue comme une liste', () async {
    const texte = 'A. Zelagof, B. Quorivaux';
    expect(await _masque(texte), texte);
  });
}

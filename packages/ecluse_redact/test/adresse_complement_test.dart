import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1004 : un complément d'adresse écrit entre la voie et le code postal
/// restait lisible entre deux morceaux masqués. Toutes les adresses sont
/// inventées.
void main() {
  const voies = [
    'rue des Lilas', 'avenue des Tilleuls', 'boulevard Zelvin', //
    'chemin de la Corvée', 'impasse des Orvaux', 'allée des Frênes',
    'place du Marché', 'route de Quorvaux', 'quai Belin', 'faubourg Nord',
  ];
  const communes = ['70000 Vesoul', '25000 Besançon', '39100 Dole'];
  const valeurs = ['4', '14', '3B', 'C', '127'];
  const dispositions = [
    (', ', ', '),
    (' - ', ' - '),
    (', ', ' '),
    (' ; ', ' ; '),
  ];
  const mots = [
    'appartement', 'Appartement', 'appt', 'appt.', 'apt.', 'étage', //
    'e\u0301tage', 'escalier', 'porte', 'bât.', 'bâtiment', 'Bât',
  ];

  String masque(String texte) {
    final entites = resolveOverlaps(const AdresseDetector().detect(texte));
    var sortie = texte;
    for (final e in entites.reversed) {
      sortie = sortie.replaceRange(e.start, e.end, '¤');
    }
    return sortie;
  }

  for (final mot in mots) {
    test('200 adresses, « $mot » : aucun mot ni numéro en clair', () {
      final fuites = <int>[];
      var i = 0;
      for (var v = 0; v < voies.length; v++) {
        for (final valeur in valeurs) {
          for (final (avant, apres) in dispositions) {
            final texte = '${v + 2} ${voies[v]}$avant$mot $valeur$apres'
                '${communes[i % communes.length]}';
            final reste = masque(texte);
            if (RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(reste)) {
              fuites.add(i);
            }
            i++;
          }
        }
      }
      expect(i, 200);
      expect(fuites, isEmpty);
    });
  }

  test('plusieurs compléments à la suite, ordinaux et « n° »', () {
    for (final complement in [
      'bât. B, 3e étage',
      '2ème étage, porte 12',
      'au 1er étage',
      'escalier C - appartement n° 14',
      'Appt 4, porte B',
      'escalier b',
    ]) {
      final texte = '12 rue des Lilas, $complement, 70000 Vesoul';
      expect(masque(texte).replaceAll(RegExp('[¤, -]'), ''), isEmpty,
          reason: complement);
    }
  });

  test('sans adresse autour, le complément reste lisible', () {
    for (final texte in [
      'Appartement 14 : fuite d\'eau',
      'Escalier C condamné, porte 3 à réparer.',
      '12 rue des Lilas\nAppartement 14 : fuite d\'eau',
      'Appartement 14, code postal 70000 Vesoul',
      'Réunion au 2e étage, 70000 Vesoul',
    ]) {
      final reste = masque(texte);
      expect(reste, contains(RegExp('Appartement 14|Escalier C|2e étage')),
          reason: texte);
    }
  });

  test('entre deux adresses, un texte qui n\'est pas un complément reste', () {
    for (final milieu in [
      'appartement 14 inondé',
      'porte fermée',
      'étage des soins',
      'appartement 14. Puis',
      'puis',
    ]) {
      final texte = '12 rue des Lilas, $milieu, 70000 Vesoul';
      expect(masque(texte), contains(milieu.split(' ').last), reason: texte);
    }
    expect(masque('12 rue des Lilas,\n\nporte 3,\n\n70000 Vesoul'),
        contains('porte 3'));
  });

  test('complément sur sa propre ligne : hors périmètre, inchangé', () {
    expect(masque('12 rue des Lilas\nBâtiment C\n70000 Vesoul'),
        contains('Bâtiment C'));
  });

  test('le sas masque le complément et restaure à l\'identique', () async {
    const texte = 'Elle habite 12 rue des Lilas, appartement 14, '
        '70000 Vesoul depuis mai.';
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, isNot(contains('appartement')));
    expect(r.maskedText, isNot(contains('14')));
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });

  test('coût linéaire sur de nombreux compléments', () {
    final texte = '12 rue des Lilas, ${'porte 3, ' * 20000}70000 Vesoul';
    final long = '12 rue des Lilas, porte 3, 70000 Vesoul\n' * 500;
    final chrono = Stopwatch()..start();
    const AdresseDetector().detect(texte);
    const AdresseDetector().detect(long);
    expect(chrono.elapsed, lessThan(const Duration(seconds: 20)));
  });
}

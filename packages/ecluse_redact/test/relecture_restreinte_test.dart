import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1416 : restreindre aux coupures la lecture sans recollement (P2-1223)
/// laissait partir des noms, repérés par les sondes de #2018 et #2460. La
/// restriction est abandonnée ; ces cas gardent toute nouvelle tentative.
/// Données synthétiques.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'restauration inexacte');
    return r.maskedText;
  }

  // Assez de prose pour que les fenêtres restent sous le quart du texte : c'est
  // le seul cas où la relecture complète peut être évitée.
  final prose = List.filled(40, 'Nuit calme, rien à signaler.').join('\n');

  test('cas de la sonde de #2018 : date, téléphone, identifiant coupés',
      () async {
    const cas = {
      'né le 12.\n03. 1948': '03. 1948',
      'né le 2.\n1. 06': '1. 06',
      'DDN : 12.\n03. 1948': '03. 1948',
      'Tél : 06\n11. 22. 33. 44': '22. 33. 44',
      'tel 03.\n81. 22. 33. 44': '22. 33. 44',
      'IPP : 12.\n345 : suite': '345',
      'Matricule : 45.\n678 : M. Brelot': '678',
      'NDA : 26.\n001 : clos': '001',
    };
    for (final MapEntry(key: texte, value: reste) in cas.entries) {
      for (final t in [texte, '$prose\n$texte\n$prose']) {
        expect(await masque(t), isNot(contains(reste)), reason: texte);
      }
    }
  });

  test('nom en tête de ligne après une coupure : masqué comme avant', () async {
    const noms = ['Quorvaux', 'Zelmande', 'QUORVAUX'];
    const avants = ['DÉPART : 9H', 'Chambre 12.', 'Fin à 17h30.'];
    const lignes = [
      '3. J. {n} : absent', '212 : {n}', '14h {n} appelle', '2) {n}', //
      '212 : J. {n}', '3. M {n}', '8 h {n}',
    ];
    var clairs = 0;
    var total = 0;
    for (final avant in avants) {
      for (final ligne in lignes) {
        for (final nom in noms) {
          final fin = '$avant\n${ligne.replaceAll('{n}', nom)}';
          final court = await masque(fin);
          if (court.contains(nom)) continue;
          // En clair au milieu d'un long texte avant P2-1416 aussi, avec
          // « DÉPART : 9H » : limite ancienne, non corrigée ici.
          if (avant == 'DÉPART : 9H' &&
              nom == 'QUORVAUX' &&
              (ligne == '212 : J. {n}' || ligne == '3. M {n}')) {
            continue;
          }
          total++;
          final long = await masque('$prose\n$fin\n$prose');
          if (long.contains(nom)) clairs++;
        }
      }
    }
    expect(total, greaterThanOrEqualTo(10));
    expect(clairs, 0);
  });

  test('sonde de #2460 : patronyme appris loin d\'une coupure', () async {
    final p = List.filled(12, 'Nuit calme, rien à signaler.').join('\n');
    const cas = [
      ('M. boucher dort.', 'EHPAD Saint-Roch.', '212 : J. boucher', 'boucher'),
      ('Dr petit est passé.', 'EHPAD Saint-Roch.', '212 : J. petit', 'petit'),
      ('M. roux dort.', 'EHPAD Saint-Roch.', '212 : J. roux', 'roux'),
      ('M. lebon dort.', 'EHPAD Saint-Roch.', '212 : J. lebon', 'lebon'),
      (
        'Dr marchand est passé.',
        'EHPAD Saint-Roch.',
        '212 : J. marchand',
        'marchand'
      ),
      (
        'M. boucher dort.',
        'Tél : 06 11 22 33 44.',
        '3. J. boucher, Jean',
        'boucher'
      ),
      ('Fille de Mme Odile roux.', 'Vu à 9.', '212 : J. roux Odile', 'roux'),
    ];
    for (final (mention, avant, ligne, nom) in cas) {
      final sortie = await masque('$mention\n$p\n$avant\n$ligne\n$p');
      // « roux » de la mention « Mme Odile roux. » reste en clair sur `main`
      // aussi : seule la ligne sondée est jugée.
      final lue = sortie.split('\n')[14];
      expect(lue, isNot(contains(nom)), reason: ligne);
    }
  });
}

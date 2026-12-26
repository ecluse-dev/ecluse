import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1198 : « J. X » et « X P. » en capitales. Une lettre à point ne prouve
/// rien : il faut une tournure de personne. Noms inventés.
void main() {
  Future<String> masque(String texte, {Dossier? dossier}) async =>
      (await Ecluse.redact(texte, dossier: dossier)).maskedText;

  const debuts = ['ZAV', 'QUOR', 'BREL', 'KEL', 'ZEL', 'VOR', 'PEL', 'DRAV'];
  const fins = ['ILLEC', 'ANT', 'ARD', 'UNEC', 'MARD'];
  final noms = [
    for (final d in debuts)
      for (final f in fins) '$d$f'
  ];

  for (final gabarit in [
    'ENTRETIEN PRÉVU AVEC E. {n} JEUDI MATIN',
    'PANSEMENT DE R. {n} REFAIT CE JOUR',
    'H. {n} SOUHAITE CHANGER DE CHAMBRE',
    'MERCI DE RAPPELER V. {n} AVANT MIDI',
    '{n} C. A REFUSÉ LA PRISE DE SANG',
    'DOSSIER DE {n} J. TRANSMIS',
    '{n} P. EST RETOURNÉ SE COUCHER',
  ]) {
    test('nom masqué : $gabarit', () async {
      final enClair = <int>[];
      for (var i = 0; i < noms.length; i++) {
        if ((await masque(gabarit.replaceAll('{n}', noms[i])))
            .contains(noms[i])) {
          enClair.add(i);
        }
      }
      expect(enClair, isEmpty);
    });
  }

  for (final temoin in [
    'SUPPLÉMENTATION EN VITAMINE C. PENDANT UN MOIS',
    'BÂTIMENT B. FERMÉ',
    'HÉPATITE B. : SÉROLOGIE DEMANDÉE',
    'LE PATIENT EN SECTEUR B. SERA VU LUNDI',
    'L’ASCENSEUR A. EST EN PANNE',
    'A. ORDRE DU JOUR DE L’ASSEMBLÉE',
    'C. SIESTE D’UNE HEURE APRÈS LE DÉJEUNER',
    'P. ARTÉRIELLE STABLE SUR LA SEMAINE',
    'T. SURVEILLÉE MATIN ET SOIR',
    'ARMOIRE L. : CLÉ PERDUE',
    'P. PLOMBERIE : PRIORITÉ DE LA SEMAINE',
    'IL NE FAUT PAS LA LEVER.',
    'VOIR FICHE A. : REMPLIE',
    'CARTE B. EXPIRE EN MAI',
    'PAYÉ PAR CARTE B.',
    'BON E. A ÉTÉ SIGNÉ',
    'LIVRET A. A ÉTÉ FERMÉ',
  ]) {
    test('témoin intact : $temoin', () async {
      expect(await masque(temoin), temoin);
    });
  }

  test('la consigne de la pièce suivante reste lisible', () async {
    final dossier = Dossier();
    await masque('ENTRETIEN AVEC E. ZAVILLEC JEUDI', dossier: dossier);
    const consigne = 'IL NE FAUT PAS LA LEVER.';
    expect(await masque(consigne, dossier: dossier), consigne);
  });

  test('une longue ligne pleine d’initiales reste rapide', () async {
    Future<int> duree(int n) async {
      final texte = 'AVEC E. ZAVILLEC ET VITAMINE D. ' * n;
      final chrono = Stopwatch()..start();
      await masque(texte);
      return chrono.elapsedMicroseconds;
    }

    await duree(200);
    final petit = await duree(500);
    final grand = await duree(2000);
    // Quatre fois plus de texte : loin des seize fois d’un coût quadratique.
    expect(grand, lessThan(petit * 12 + 2000000));
  });
}

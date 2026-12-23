import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1029 : derrière « Prénom I. », un mot de planning, de soin, de fonction
/// ou une étiquette était lu comme le patronyme (sonde sur #1553). Noms
/// inventés ; familles de témoins reprises de la sonde.
void main() {
  Future<String> masque(String texte, [Dossier? dossier]) async {
    final r = await Ecluse.redact(texte, dossier: dossier);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  const suitesDeSoin = [
    'Lever à 8 h.',
    'Nuit calme.',
    'Selles ce matin.',
    'Kiné demain.',
    'Pansement refait.',
    'Orientation en cours.',
    'Constipation depuis trois jours.',
    'Repas à 12 h.',
    'Douche ce matin.',
    'Bilan demain.',
    'Glycémie à 8h.',
    'Change à 14 h.',
    'Coucher à 20 h.',
    'Perfusion depuis hier.',
    'Fièvre depuis hier.',
    'Marche avec aide.',
    'Sieste.',
    'Kiné.',
    'Refus.',
    'RAS.',
    'Appétit est bon.',
    'Tension est stable.',
    'Sortie demain.',
    'SAMU prévu.',
    'USLD.',
  ];

  for (final avant in ['Vu Claire L. ', 'Vu Mme Claire L. ']) {
    test('soins après « $avant» : le mot reste lisible', () async {
      for (final suite in suitesDeSoin) {
        expect(await masque('$avant$suite'), endsWith(suite), reason: suite);
      }
    });
  }

  test('planning : « Prénom I. » suivi d’un poste ou d’une absence', () async {
    for (final mot in [
      'RTT',
      'Congés',
      'Nuit',
      'Astreinte',
      'Maladie',
      'Récup',
      'Coupé',
      'Journée',
    ]) {
      final sortie = await masque('Planning : Claire L. $mot\nPaul R. $mot');
      expect(sortie, endsWith(' $mot'), reason: mot);
      expect(sortie, contains('. $mot\n'), reason: mot);
    }
  });

  test('signature : le sigle de fonction reste lisible', () async {
    for (final sigle in ['ASG', 'MK', 'ASV', 'IPA', 'AVS']) {
      expect(await masque('Transmissions : Claire L. $sigle.'),
          endsWith(' $sigle.'));
    }
  });

  test('« Tél » n’est jamais masqué', () async {
    for (final t in [
      'Visa : Claire L. Tél. 03 84 00 00 00',
      'Visa : Mme Claire L. Tél : 03 84 00 00 00',
      'Claire L. TÉL. 03 84 00 00 00',
      'Claire L. Tel. 03 84 00 00 00',
    ]) {
      expect((await masque(t)).toLowerCase(),
          anyOf(contains('tél'), contains('tel.')),
          reason: t);
    }
  });

  test('un tel mot n’est pas repris dans le dossier', () async {
    final dossier = Dossier();
    await masque('Vu Claire L. Selles ce matin.', dossier);
    expect(await masque('Surveiller les selles. Selles liquides.', dossier),
        'Surveiller les selles. Selles liquides.');
  });

  test('suivi d’un verbe de personne, le mot reste un nom masqué', () async {
    for (final t in [
      'Vu Claire L. Marche a appelé.',
      'Vu Claire L. Douche demande un retour.',
      'Vu Mme Claire L. Coupé est venue hier.',
      'Vu Claire L. Journée rappelle demain.',
    ]) {
      expect(await masque(t),
          isNot(matches(RegExp('Marche|Douche|Coupé|Journée'))),
          reason: t);
    }
  });

  test('sans civilité, ce nom ambigu n’est pas appris par le dossier',
      () async {
    final dossier = Dossier();
    await masque('Vu Claire L. Marche a appelé.', dossier);
    expect(await masque('Marche avec aide.', dossier), 'Marche avec aide.');
  });

  test('suivi d’un second mot de nom, les deux restent masqués', () async {
    final sortie = await masque('Vu Claire L. Marche Kelbrun.');
    expect(sortie, isNot(contains('Marche')));
    expect(sortie, isNot(contains('Kelbrun')));
  });

  // « Garde », « Pause » : patronymes fréquents, hors des familles de la sonde,
  // gardés masqués.
  test('un patronyme fréquent hors de la liste reste masqué', () async {
    for (final nom in ['Garde', 'Pause', 'Bernard', 'Petit']) {
      expect(
          await masque('Compte rendu de David B. $nom.'), isNot(contains(nom)));
    }
  });
}

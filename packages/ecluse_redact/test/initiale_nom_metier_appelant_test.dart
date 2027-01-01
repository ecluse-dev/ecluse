import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1400 : « J. Nom » signé avec son métier, ou derrière « Appelant : ».
/// Tous les patronymes sont inventés.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  const debuts = [
    'Zor',
    'Quor',
    'Zav',
    'Brel',
    'Vaux',
    'Grim',
    'Fel',
    'Drav',
    'Pell',
    'Kerv'
  ];
  const fins = [
    'bavel',
    'vaux',
    'rillec',
    'donnet',
    'quier',
    'lasson',
    'montel',
    'gueret',
    'zanne',
    'ofski'
  ];
  final noms = [
    for (final d in debuts)
      for (final f in fins) '$d$f',
  ];

  test('100 patronymes en signature avec métier : aucun en clair', () async {
    const formes = [', MKDE', ', IDE', ' AS', ', kinésithérapeute'];
    for (var i = 0; i < noms.length; i++) {
      final sortie = await masque(
          'Vu ce matin.\nJ. ${noms[i]}${formes[i % formes.length]}');
      expect(sortie, isNot(contains(noms[i])), reason: '#$i');
    }
  });

  test('100 patronymes derrière « Appelant : » : aucun en clair', () async {
    const formes = [
      'Appelant : ',
      'Appelante : ',
      'APPELANT : ',
      'Rédigé par : '
    ];
    for (var i = 0; i < noms.length; i++) {
      final sortie = await masque('${formes[i % formes.length]}J. ${noms[i]}');
      expect(sortie, isNot(contains(noms[i])), reason: '#$i');
    }
  });

  test('germes et sigles restent comme avant', () async {
    const sigles = [
      'CHSCT',
      'CSE',
      'EHPAD',
      'ESAT',
      'IME',
      'SSIAD',
      'SAVS',
      'MAS',
      'FAM',
      'CCAS',
      'CPAM',
      'ARS',
      'MDPH',
      'CDAPH',
      'APA',
      'PCH',
      'AAH',
      'ALD',
      'HAD',
      'USLD',
      'SSR',
      'CMP',
      'CATTP',
      'SAMSAH',
      'SESSAD',
      'ITEP',
      'IEM',
      'MECS',
      'CHRS',
      'CADA',
      'CAF',
      'MSA',
      'URSSAF',
      'RGPD',
      'DPO',
      'DUERP',
      'QVT',
      'RTT',
      'CDI',
      'CDD',
      'RDV',
      'CR',
      'PV',
      'ODJ',
      'GIR',
      'AGGIR',
      'PAI',
      'PPA',
      'ECBU',
      'BHRe'
    ];
    expect(sigles, hasLength(50));
    for (final sigle in sigles) {
      final texte = 'Vu ce matin.\nJ. $sigle, IDE';
      expect(await masque(texte), texte, reason: sigle);
    }
    for (final germe in ['E. Coli', 'S. Aureus']) {
      for (final texte in ['Vu ce matin.\n$germe, IDE', 'Appelant : $germe']) {
        expect(await masque(texte), texte);
      }
    }
  });
}

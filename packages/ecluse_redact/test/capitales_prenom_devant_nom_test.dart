import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1207 : « M. JEAN X DORT. » masquait le tout, mais n'apprenait rien :
/// « X RAPPELLE. » partait en clair. Noms inventés.
void main() {
  final noms = [
    for (final a in [
      'ZAV',
      'QUOR',
      'BREL',
      'KELB',
      'OUDR',
      'ZELM',
      'VAUQ',
      'DRIM',
      'PLOV',
      'GRAZ',
    ])
      for (final b in ['ILL', 'UV', 'AN', 'ORB', 'ESK'])
        for (final c in ['EC', 'ARD', 'IN', 'OT']) '$a$b$c',
  ];
  const formes = [
    'M. JEAN {} DORT.',
    'M. JEAN {} EST LÀ.',
    'MME ODILE {} REVIENT DEMAIN.',
    'M. PAUL {} A BIEN DORMI.',
    'MME MARIE {} VA MIEUX.',
    'M. PIERRE {} CE MATIN.',
    'M. JEAN {} NE DORT PAS.',
    'MME ROSE {} ET SA FILLE SONT VENUES.',
    'M. KARIM {} SE LÈVE.',
    'M. JEAN {} RAPPELLE.',
  ];

  Future<String> suite(String premiere, String seconde) async {
    final dossier = Dossier();
    await Ecluse.redact(premiere, dossier: dossier);
    return (await Ecluse.redact(seconde, dossier: dossier)).maskedText;
  }

  test('200 noms, dix phrases : rien en clair, texte et pièce suivante',
      () async {
    for (var i = 0; i < noms.length; i++) {
      final nom = noms[i];
      final phrase = formes[i % formes.length].replaceAll('{}', nom);
      final texte = await Ecluse.redact('$phrase $nom RAPPELLE.');
      expect(texte.maskedText, isNot(contains(nom)), reason: 'cas $i');
      expect(await suite(phrase, '$nom RAPPELLE.'), isNot(contains(nom)),
          reason: 'cas $i');
    }
  });

  test('la négation reste, derrière le nom repris et ailleurs', () async {
    const premiere = 'M. JEAN ZAVRILLEC DORT.';
    expect(await suite(premiere, 'IL NE FAUT PAS LA LEVER.'),
        'IL NE FAUT PAS LA LEVER.');
    expect(await suite(premiere, 'ZAVRILLEC NE DOIT PAS SE LEVER.'),
        endsWith(' NE DOIT PAS SE LEVER.'));
    expect(await suite(premiere, 'ZAVRILLEC SANS GLUTEN.'),
        endsWith(' SANS GLUTEN.'));
  });

  test('un mot du soin derrière « M. SIMON » n’apprend rien', () async {
    for (final mot in ['CHUTE', 'SELLES', 'TENSION', 'REPAS', 'DOULEUR']) {
      for (final phrase in [
        'M. SIMON $mot CE MATIN.',
        'M. PAUL $mot EST NORMAL.',
      ]) {
        expect(await suite(phrase, '$mot SANS GRAVITÉ.'), '$mot SANS GRAVITÉ.',
            reason: phrase);
      }
    }
  });

  // P2-1246 : avec « À … » derrière le verbe, la mention est de confiance 0,7
  // et le patronyme n'était pas appris.
  test('200 noms devant « DORT À … » : repris seul à la pièce suivante',
      () async {
    const suites = [
      'M. JEAN {} DORT À LA CHAMBRE.',
      'MME ODILE {} DORT À L’EHPAD.',
      'M. PAUL {} MANGE À LA CANTINE.',
      'MME ROSE {} RESTE À LA MAISON.',
    ];
    for (var i = 0; i < noms.length; i++) {
      final nom = noms[i];
      final phrase = suites[i % suites.length].replaceAll('{}', nom);
      final casse = '${nom[0]}${nom.substring(1).toLowerCase()}';
      expect(await suite(phrase, 'Vu $casse ce matin.'),
          allOf(isNot(contains(casse)), endsWith(' ce matin.')),
          reason: 'cas $i');
      expect(await suite(phrase, '$nom SANS GLUTEN.'),
          allOf(isNot(contains(nom)), endsWith(' SANS GLUTEN.')),
          reason: 'cas $i');
      // Ni « NE », ni « SE », ni « À » ne partent avec le nom.
      expect(
          await suite(phrase, '$nom NE DOIT PAS SE LEVER À JEUN.'),
          allOf(
              isNot(contains(nom)), endsWith(' NE DOIT PAS SE LEVER À JEUN.')),
          reason: 'cas $i');
      // Le verbe de la première pièce est déjà masqué sur `main` quand il
      // revient (voir `LIMITES.md`) : seul le nom est vérifié ici.
      expect(await suite(phrase, '$nom DORT.'), isNot(contains(nom)),
          reason: 'cas $i');
    }
  });

  test('« À … » derrière un mot du soin n’apprend rien', () async {
    for (final mot in ['CHUTE', 'SELLES', 'TENSION', 'REPAS', 'DOULEUR']) {
      expect(
          await suite('M. PAUL $mot DORT À LA CHAMBRE.', '$mot SANS GRAVITÉ.'),
          '$mot SANS GRAVITÉ.',
          reason: mot);
    }
  });
}

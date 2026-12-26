import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1208 : « Quorvaux J. : pansement fait. Quorvaux dort. » : la seconde
/// mention restait en clair. Noms inventés.
void main() {
  final noms = [
    for (final a in [
      'Zav',
      'Quor',
      'Brel',
      'Kelb',
      'Oudr',
      'Zelm',
      'Vauq',
      'Drim',
      'Plov',
      'Graz',
    ])
      for (final b in ['ill', 'uv', 'an', 'orb', 'esk'])
        for (final c in ['ec', 'ard', 'in', 'ot']) '$a$b$c',
  ];

  Future<String> masque(String texte, [Dossier? dossier]) async =>
      (await Ecluse.redact(texte, dossier: dossier)).maskedText;

  test('200 noms : la seconde mention est masquée, même texte', () async {
    const formes = [
      '{} J. : pansement fait. {} dort.',
      '- {} M. – toilette faite.\nVu {} à midi.',
      '08h00 {} P. : refus. Appeler la fille de {}.',
      '{} J.-P. (ch. 4) : ras.\n{} a bien mangé.',
    ];
    for (var i = 0; i < noms.length; i++) {
      final texte = formes[i % formes.length].replaceAll('{}', noms[i]);
      expect(await masque(texte), isNot(contains(noms[i])), reason: 'cas $i');
    }
  });

  test('200 noms : repris à la pièce suivante, casse ordinaire et capitales',
      () async {
    for (var i = 0; i < noms.length; i++) {
      final nom = noms[i];
      for (final reprise in ['$nom dort.', '${nom.toUpperCase()} DORT.']) {
        final dossier = Dossier();
        await masque('$nom J. : pansement fait.', dossier);
        expect((await masque(reprise, dossier)).toLowerCase(),
            isNot(contains(nom.toLowerCase())),
            reason: 'cas $i');
      }
    }
  });

  test('restauration', () async {
    const texte = 'Zavrillec J. : pansement fait. Zavrillec dort.';
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });

  test('un mot de classement ou de chose n’est jamais repris', () async {
    for (final mot in [
      'Annexe',
      'Salle',
      'Lettre',
      'Courrier',
      'Compartiment',
      'Feuille',
      'Vitamine',
      'Hépatite',
      'Planning',
      'Tableau',
      'Bon',
      'Carnet',
      'Registre',
      'Couloir',
      'Lot',
    ]) {
      final dossier = Dossier();
      final premiere = await masque('$mot B. : joint. $mot suivant.', dossier);
      expect(premiere, endsWith(' $mot suivant.'), reason: mot);
      expect(await masque('$mot à signer.', dossier), '$mot à signer.',
          reason: mot);
    }
  });
}

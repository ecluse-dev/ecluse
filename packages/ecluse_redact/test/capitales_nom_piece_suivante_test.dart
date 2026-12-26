import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1183 : « M. X EST LÀ. » puis, à la pièce suivante, « X A BIEN DORMI. ».
/// La mention derrière la civilité avale la suite, et le dossier n'apprenait X
/// que devant un verbe de la liste. Noms inventés.
void main() {
  const debuts = [
    'ZAV', 'QUOR', 'BREL', 'KEL', 'ZEL', 'VOR', 'PEL', 'DRAV', 'GRIM',
    'TORV', //
    'MAUB', 'FLOC', 'HARN', 'JOUV', 'SERV', 'CAZ', 'NORV', 'PLOU', 'RABU',
    'VILL',
  ];
  const fins = [
    'RILLEC', 'VANT', 'ARD', 'UNEC', 'MARD', 'ELIN', 'OCHE', 'ONNET',
    'ISSAC', //
    'UGNE',
  ];
  const phrases = [
    'EST LÀ.',
    'EST VENU CE MATIN.',
    'A BIEN DORMI.',
    'A MAL AU DOS.',
    'A ÉTÉ VU.',
    'EST SORTI HIER SOIR.',
    'ET SA FILLE SONT VENUS.',
    'CE MATIN VA BIEN.',
    'S’EST PLAINT.',
    'DORT.',
  ];
  const consigne = 'IL NE FAUT PAS LA LEVER.';

  for (final civilite in ['M.', 'MME']) {
    test('200 noms derrière « $civilite » : 0 en clair à la pièce suivante',
        () async {
      final noms = [
        for (final d in debuts)
          for (final f in fins) '$d$f'
      ];
      final enClair = <int>[];
      for (var i = 0; i < noms.length; i++) {
        final dossier = Dossier();
        final phrase = phrases[i % phrases.length];
        final premiere = await Ecluse.redact('$civilite ${noms[i]} $phrase',
            dossier: dossier);
        final suivante =
            await Ecluse.redact('${noms[i]} A BIEN DORMI.', dossier: dossier);
        final libre = await Ecluse.redact(consigne, dossier: dossier);
        if (premiere.maskedText.contains(noms[i]) ||
            suivante.maskedText.contains(noms[i])) {
          enClair.add(i);
        }
        expect(libre.maskedText, consigne);
      }
      expect(enClair, isEmpty);
    });
  }

  // Seul le nom est appris : la suite de la mention reste lisible ensuite.
  for (final (premiere, suivante) in [
    ('M. ZAVRILLEC EST VENU CE MATIN.', 'LE FILS EST VENU CE MATIN.'),
    ('MME ZAVRILLEC A ÉTÉ VUE.', 'LE MÉDECIN A ÉTÉ PRÉVENU.'),
    ('M. ZAVRILLEC ET SA FILLE SONT VENUS.', 'SA FILLE ET SON FILS.'),
  ]) {
    test('« $premiere » puis « $suivante » reste lisible', () async {
      final dossier = Dossier();
      await Ecluse.redact(premiere, dossier: dossier);
      final r = await Ecluse.redact(suivante, dossier: dossier);
      expect(r.maskedText, suivante);
    });
  }

  // Le nom est repris seul : le mot qui le suit, négation comprise, reste.
  for (final (suivante, attendu) in [
    ('ZAVRILLEC NE DOIT PAS SE LEVER.', ' NE DOIT PAS SE LEVER.'),
    ('ZAVRILLEC PAS DE SEL.', ' PAS DE SEL.'),
    ('ZAVRILLEC SANS GLUTEN.', ' SANS GLUTEN.'),
  ]) {
    test('après « M. X EST LÀ. », « $suivante » garde sa suite', () async {
      final dossier = Dossier();
      await Ecluse.redact('M. ZAVRILLEC EST LÀ.', dossier: dossier);
      final r = await Ecluse.redact(suivante, dossier: dossier);
      expect(r.maskedText, endsWith(attendu));
      expect(r.maskedText, isNot(contains('ZAVRILLEC')));
    });
  }
}

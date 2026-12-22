import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-846, reprise (décision 241) : les 58 numéros et dates que la première
/// version de la PR #1368 laissait repartir en clair (rapport de sonde). Chaque
/// texte doit être masqué comme sur la base. Valeurs synthétiques.
void main() {
  const cas = <(String, String)>[
    // R1
    ('Groupe III 152 567 à vérifier', 'Groupe [FINESS_1] à vérifier'),
    // R1
    ('Mme Garnier, groupe III 570 016', '[NOM_1], groupe [FINESS_1]'),
    // R1
    ('Type III 691 051 M. Perrin', 'Type [FINESS_1] [NOM_1]'),
    // R1
    ('Section III 230 447 21000 Dijon', 'Section [FINESS_1] [ADRESSE_1]'),
    // R1
    ('Classe III 194 338\nMme Roche Julie', 'Classe [FINESS_1]\n[NOM_1]'),
    // R1
    ('Niveau\tIII 305 165 PERRIN Julie', 'Niveau\t[FINESS_1] [NOM_1]'),
    // R1
    ('Article III 152 567 Cabinet Roche', 'Article [FINESS_1] Cabinet Roche'),
    // R1
    ('Titre III 570 016 Dr Lemaire', 'Titre [FINESS_1] Dr [NOM_1]'),
    // R1
    (
      'Dossier du groupe III 691 051 née le 12/03/1950',
      'Dossier du groupe [FINESS_1] née le [DATE_NAISSANCE_1]'
    ),
    // R1
    ('GARNIER, Paul – Grade III 230 447', '[NOM_1] – Grade [FINESS_1]'),
    // R1
    (
      'Clinique des Tilleuls, groupe III 194 338',
      '[ETABLISSEMENT_1], groupe [FINESS_1]'
    ),
    // R1
    ('Partie III 305 165 suite', 'Partie [FINESS_1] suite'),
    // R2
    ('Chambre 214 23O 010 175', 'Chambre 214 [FINESS_1]'),
    // R2
    ('7O1 586 729 112 lits', '[FINESS_1] 112 lits'),
    // R2
    (
      'Mme Perrin Julie chambre 108 23O 162 539',
      '[NOM_1] chambre 108 [FINESS_1]'
    ),
    // R2
    (
      '73O 869 955 250 places, 21000 Dijon',
      '[FINESS_1] 250 places, [ADRESSE_1]'
    ),
    // R2
    ('Bât 102 O16 880 007 M. Roche', 'Bât 102 [FINESS_1] [NOM_1]'),
    // R2
    ('8O3 059 161 9O0 384 272', '[FINESS_1] [FINESS_2]'),
    // R2
    ('Garnier Paul 305 9O0 384 272', '[NOM_1] 305 [FINESS_1]'),
    // R2
    (
      'Tél. standard poste 412 O48 222 129',
      'Tél. standard poste 412 [FINESS_1]'
    ),
    // R2
    ('7O4 403 229 118 rue des Lilas', '[FINESS_1] [ADRESSE_1]'),
    // R2
    (
      'EHPAD Les Tilleuls 120 62O 174 441',
      '[ETABLISSEMENT_1] [FINESS_1] [FINESS_2]'
    ),
    // R2
    ('O71 358 634\t204', '[FINESS_1]\t204'),
    // R2
    ('Lit 101\u00A0O37 643 517', 'Lit 101\u00A0[FINESS_1]'),
    // R2
    ('92O 659 489 330\nMme Roche', '[FINESS_1] [FINESS_2]\n[NOM_1]'),
    // R2
    (
      'Dr Lemaire 22O 077 887 150 patients',
      'Dr [NOM_1] [FINESS_1] 150 patients'
    ),
    // R2
    ('Code 700 82O 484 731 21000 Dijon', 'Code 700 [FINESS_1] [ADRESSE_1]'),
    // R3
    (
      'RPPS noté ‘1141O 86912 4’ sur la fiche',
      'RPPS noté ‘[RPPS_1]’ sur la fiche'
    ),
    // R3
    ('Code \'23O50 36241 9\' transmis', 'Code \'[RPPS_1]\' transmis'),
    // R3
    ('Dr Lemaire (3816O 53656 1\'), Dijon', 'Dr [NOM_1] ([RPPS_1]\'), Dijon'),
    // R3
    ('PERRIN, Julie – ‘73 25O 323 0’', '[NOM_1] – ‘[FINESS_1]’'),
    // R4
    ('Tél +33 (O)6 39 98 12 34', 'Tél [TELEPHONE_1]'),
    // R4
    (
      'Mme Roche, portable +33 (O)6 39 98 45 67',
      '[NOM_1], portable [TELEPHONE_1]'
    ),
    // R4
    ('Tél : +33 (o)1 99 00 12 34 M. Perrin', 'Tél : [TELEPHONE_1] [NOM_1]'),
    // R4
    (
      'Joindre Julie Garnier au +33 l 99 00 45 67',
      'Joindre [NOM_1] au [TELEPHONE_1]'
    ),
    // R4
    ('Tél +33 I 99 00 45 67', 'Tél [TELEPHONE_1]'),
    // R4
    ('Tél 0033 (O)6 39 98 22 33 21000 Dijon', 'Tél [TELEPHONE_1] [ADRESSE_1]'),
    // R4
    (
      'Fax +33(O)3 53 01 22 33\nCabinet Roche',
      'Fax [TELEPHONE_1]\nCabinet Roche'
    ),
    // R4
    ('Née le l/O3/1952', 'Née le [DATE_NAISSANCE_1]'),
    // R4
    ('Né le l.O3.1952 à Dijon', 'Né le [DATE_NAISSANCE_1] à Dijon'),
    // R4
    ('Née le l mars 1952', 'Née le [DATE_NAISSANCE_1]'),
    // R4
    ('né le l/l2/1948 M. Garnier', 'né le [DATE_NAISSANCE_1] [NOM_1]'),
    // R4
    ('DDN : l5/l/1950', 'DDN : [DATE_NAISSANCE_1]'),
    // R4
    ('Mme Perrin, née le O/O3/1952', '[NOM_1], née [NOM_2][DATE_NAISSANCE_1]'),
    // R4
    ('Née le 12/l/1950', 'Née le [DATE_NAISSANCE_1]'),
    // R4
    ('Né le l-O5-1945', 'Né le [DATE_NAISSANCE_1]'),
    // R4
    (
      'Née le\u00A0l/O3/1952\nPERRIN, Julie',
      'Née le\u00A0[DATE_NAISSANCE_1]\n[NOM_1]'
    ),
    // R5
    ('Née le Il mars 1952', 'Née [NOM_1] [DATE_NAISSANCE_1]'),
    // R5
    ('Né le Il novembre 1948 à Dijon', 'Né le [DATE_NAISSANCE_1] à Dijon'),
    // R5
    ('M. Garnier, né le Il août 1950', '[NOM_1], né le [DATE_NAISSANCE_1]'),
    // R5
    (
      'Mme Roche née le Il janvier 1961, chambre 4',
      '[NOM_1] née [NOM_2] [DATE_NAISSANCE_1], chambre 4'
    ),
    // R5
    ('DDN : Il mai 1939', 'DDN : [DATE_NAISSANCE_1]'),
    // R5
    (
      'Date de naissance : Il juin 1955',
      'Date de naissance : [DATE_NAISSANCE_1]'
    ),
    // R5
    (
      'PERRIN Julie, née le\u00A0Il\u00A0juillet 1944',
      '[NOM_1], née [NOM_2]\u00A0[DATE_NAISSANCE_1]'
    ),
    // R5
    (
      'Né le Il septembre 1970\nDr Lemaire',
      'Né le [DATE_NAISSANCE_1]\nDr [NOM_1]'
    ),
    // R5
    ('né le Il avril 1950', 'né le [DATE_NAISSANCE_1]'),
    // R5
    ('Née le Il décembre 2O11', 'Née [NOM_1] [DATE_NAISSANCE_1]'),
    // R5
    ('Tél +49 30 1234 56 Il svp', 'Tél [TELEPHONE_1] [TELEPHONE_2] svp'),
  ];

  test('58 cas', () => expect(cas, hasLength(58)));

  for (final (texte, attendu) in cas) {
    test(texte.replaceAll('\n', '⏎'), () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, attendu);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }
}

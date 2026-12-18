import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-714 : derrière « dossier de », « à la demande de » ou « entretien avec »,
/// un nom de trois mots (prénom + deux noms, ou prénom + nom + « de » + nom)
/// est masqué en entier. Avant : le troisième mot restait en clair (98 % des
/// cas, mesure P2-705). Chemin mesuré : `Ecluse.redact` (ce que reçoit le LLM).
/// Noms synthétiques ; aucun texte réel.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  const prenoms = ['julien', 'sophie', 'thomas', 'marie'];
  const duos = [
    ['vasseur', 'perrot'],
    ['chevrier', 'verdier'],
    ['lacombe', 'tarvenic'],
  ];
  const contextes = [
    'le dossier de',
    'suite à la demande de',
    'compte rendu : entretien avec',
  ];

  String casse(String s, String forme) => switch (forme) {
        'minuscules' => s,
        'phrase' => s[0].toUpperCase() + s.substring(1),
        _ => s.toUpperCase(),
      };

  for (final forme in ['minuscules', 'phrase', 'capitales']) {
    group('trois mots, $forme', () {
      test('prénom + deux noms : aucun mot en clair', () async {
        var n = 0;
        for (final ctx in contextes) {
          for (final p in prenoms) {
            for (final d in duos) {
              final texte =
                  casse('$ctx $p ${d[0]} ${d[1]} est incomplet', forme);
              final r = await masque(texte);
              for (final mot in [p, d[0], d[1]]) {
                expect(r.toLowerCase().contains(mot), isFalse,
                    reason: 'mot en clair (forme $forme, cas $n)');
              }
              expect(r.toLowerCase(), contains('est incomplet'),
                  reason: 'mot suivant avalé (cas $n)');
              n++;
            }
          }
        }
        expect(n, 36);
      });

      test('prénom + nom + « de » + nom : aucun mot en clair', () async {
        var n = 0;
        for (final ctx in contextes) {
          for (final p in prenoms) {
            for (final d in duos) {
              final texte =
                  casse('$ctx $p ${d[0]} de ${d[1]} est incomplet', forme);
              final r = await masque(texte);
              for (final mot in [p, d[0], d[1]]) {
                expect(r.toLowerCase().contains(mot), isFalse,
                    reason: 'mot en clair (forme $forme, cas $n)');
              }
              expect(r.toLowerCase(), contains('est incomplet'),
                  reason: 'mot suivant avalé (cas $n)');
              n++;
            }
          }
        }
        expect(n, 36);
      });
    });
  }

  group('prénom inconnu du gazetteer', () {
    test('trois mots en clair avant : plus aucun en clair', () async {
      for (final texte in [
        'le dossier de yaroslav vasseur perrot est incomplet',
        'le dossier de yaroslav vasseur de lorme est incomplet',
        'à la demande de zorglub chevrier verdier est incomplet',
        'DOSSIER DE YAROSLAV VASSEUR PERROT EST INCOMPLET',
      ]) {
        final r = (await masque(texte)).toLowerCase();
        for (final mot in [
          'yaroslav',
          'zorglub',
          'vasseur',
          'perrot',
          'lorme',
          'chevrier',
          'verdier'
        ]) {
          expect(r.contains(mot), isFalse, reason: '$mot en clair');
        }
        expect(r, contains('est incomplet'));
      }
    });
  });

  group('aucun mot suivant avalé dans le jeton', () {
    const suites = [
      'est incomplet',
      'a été transmis',
      'arrive demain',
      'mardi prochain',
      'du 12 mars 2026',
      'de sortie est signé',
      'de soins infirmiers',
      'du service',
      '12/03/2026',
      'le 5 mars',
      'manque encore',
      'reste ouvert',
    ];
    for (final suite in suites) {
      test(suite, () async {
        final r = await masque('le dossier de julien vasseur perrot $suite');
        expect(r.contains('perrot'), isFalse);
        expect(r.contains('vasseur'), isFalse);
        expect(r.contains(suite), isTrue, reason: 'suite avalée : $suite');
      });
    }
  });

  test('« ep. » et « épouse » ne sont pas un troisième mot de nom', () async {
    for (final lien in ['ep.', 'épouse', 'née']) {
      final r = await masque('dossier de julien vasseur $lien perrot signé');
      expect(r, contains(lien), reason: 'lien avalé : $lien');
    }
  });

  group('ne démasque rien', () {
    test('prénom + un nom reste masqué', () async {
      final r = await masque('le dossier de julien vasseur est incomplet');
      expect(r.contains('julien'), isFalse);
      expect(r.contains('vasseur'), isFalse);
      expect(r, contains('est incomplet'));
    });
    test('sans contexte de nom, comportement d\'avant', () async {
      final r = await masque('rendez-vous julien vasseur perrot demain');
      expect(r.contains('julien'), isFalse);
    });
  });

  // Cas de la sonde de #1153 (décision 172) : régressions, textes inventés.
  group('sonde de #1153 : patronyme repris seul', () {
    const phrases = [
      'le dossier de julien vasseur perrot est incomplet. vasseur a rappelé hier.',
      'le dossier de julien vasseur perrot est incomplet.\nvasseur sera revu mardi.',
      'entretien avec julien vasseur perrot. le traitement de vasseur est arrêté.',
      'à la demande de sophie lacombe verdier, la visite de lacombe est reportée.',
      'le dossier de julien vasseur de lorme est incomplet. vasseur a rappelé.',
      'le dossier de julien vasseur de besançon est clos. vasseur a rappelé.',
      'le dossier de julien vasseur perrot est incomplet ‖ vasseur a rappelé hier.',
    ];
    for (final texte in phrases) {
      test(texte.replaceAll('\n', ' / '), () async {
        final r = await masque(texte);
        final patronyme =
            RegExp(r'(vasseur|lacombe)').firstMatch(texte)!.group(0)!;
        expect(r.contains(patronyme), isFalse,
            reason: 'patronyme repris seul laissé en clair');
      });
    }
  });

  group('sonde de #1153 : seconde personne collée', () {
    const phrases = [
      ['le dossier de julien vasseur sophie perrot est incomplet', 'perrot'],
      ['dossier de julien vasseur\tsophie perrot', 'perrot'],
      ['entretien avec julien vasseur marie lacombe et le tuteur', 'lacombe'],
      ['à la demande de julien vasseur sophie chevrier', 'chevrier'],
      ['le dossier de jean paul marie vasseur est incomplet', 'vasseur'],
      ['dossier de julien vasseur thomas lacombe sophie chevrier', 'chevrier'],
      ['à la demande de julien vasseur de sophie perrot', 'perrot'],
      ['le dossier de yaroslav vasseur sophie perrot est incomplet', 'perrot'],
      ['le dossier de vasseur zorglub thomas lacombe', 'lacombe'],
      ['dossier de julien vasseur tuteur thomas lacombe', 'lacombe'],
      ['Entretien avec julien vasseur sophie perrot.', 'perrot'],
    ];
    for (final c in phrases) {
      test(c[0].replaceAll('\t', ' '), () async {
        final r = await masque(c[0]);
        expect(r.contains(c[1]), isFalse, reason: 'seconde personne en clair');
      });
    }
  });

  group('sonde de #1153 : établissement collé', () {
    const phrases = [
      'entretien avec julien vasseur du foyer les tilleuls à dole',
      'entretien avec julien vasseur de ehpad les tilleuls',
      'entretien avec julien vasseur du chu de besançon',
      'entretien avec julien vasseur de clinique saint-martin',
      'entretien avec yaroslav vasseur ehpad les tilleuls',
      'entretien avec yaroslav vasseur foyer les tilleuls à dole',
      'le dossier de julien vasseur ehpad les tilleuls est clos',
      'le dossier de julien vasseur foyer les tilleuls est clos',
      'le dossier de julien vasseur clinique saint-martin est clos',
      'le dossier de julien vasseur résidence les lilas est clos',
      'le dossier de julien vasseur hôpital de vesoul est clos',
      'le dossier de julien vasseur chu de besançon est clos',
      'le dossier de julien vasseur mas les genêts est clos',
      'le dossier de julien vasseur fam les cèdres est clos',
    ];
    for (final texte in phrases) {
      test(texte, () async {
        final r = await masque(texte);
        expect(r, contains('[ETABLISSEMENT_'),
            reason: 'établissement non détecté');
      });
    }
  });

  group('sonde de #1153 : mot suivant lisible', () {
    const phrases = [
      ['le dossier de julien vasseur incomplet à relire', 'incomplet'],
      ['le dossier de julien vasseur urgent à relire', 'urgent'],
      ['le dossier de julien vasseur transmis à relire', 'transmis'],
      ['le dossier de julien vasseur clos à relire', 'clos'],
      ['le dossier de julien vasseur ouvert à relire', 'ouvert'],
      ['le dossier de julien vasseur prêt à relire', 'prêt'],
      ['le dossier de julien vasseur copie à relire', 'copie'],
      ['le dossier de julien vasseur original à relire', 'original'],
      ['le dossier de julien vasseur pension à relire', 'pension'],
      ['le dossier de julien vasseur logement à relire', 'logement'],
      ['le dossier de julien vasseur budget à relire', 'budget'],
      ['le dossier de julien vasseur facture à relire', 'facture'],
      ['le dossier de julien vasseur bon à relire', 'bon'],
      ['le dossier de julien vasseur version deux à relire', 'version'],
      ['dossier de julien vasseur fille sophie lacombe', 'fille'],
      ['dossier de julien vasseur mère sophie lacombe', 'mère'],
      ['à la demande de julien vasseur du cabinet lacombe', 'cabinet'],
      ['le dossier de julien vasseur mobile 06 12 34 56 78', 'mobile'],
    ];
    for (final c in phrases) {
      test(c[0], () async {
        final r = await masque(c[0]);
        expect(r.contains(c[1]), isTrue, reason: 'mot suivant avalé : ${c[1]}');
      });
    }
  });
}

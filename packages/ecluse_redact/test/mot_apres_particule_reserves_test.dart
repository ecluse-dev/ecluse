import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-528 (décision 103, réserve de #868) : la prolongation de particule de
/// P2-489 absorbait, derrière « Mme Anne VAN DER » ou « Dr Paul DE LA », une
/// étiquette de formulaire, un mot d'usage ou un sigle en capitales
/// (« PORTABLE », « SECU », « SEANCE », « CMU »…) : l'étiquette disparaissait
/// avec le nom, et sa donnée perdait son libellé. La sonde de #868 (4e passage)
/// comptait 7 étiquettes sur 20, 4 mots d'usage sur 16, 2 sigles sur 12 et 6
/// étiquettes suivies de leur donnée sur 16.
///
/// Les onze mots retirés ne sont ni patronyme ni prénom des trois fichiers
/// INSEE du dépôt (vérifié ici, pas seulement à la main). `DOMICILE`, `PRISE`,
/// `MAISON`, `CRECHE`, `PAIX`, `ROSA`, `MOTTE`, `COSTA`, `FONTAINE`, `ROCHE` et
/// `BERG` en sont : ils restent absorbés, comme avant (principe 0). Données
/// synthétiques ; chemin mesuré : `Ecluse.redact` puis `restore`.
void main() {
  const retires = [
    'PORTABLE', 'CODE', 'PROFESSION', 'SECU', 'FAX', 'MOBILE', //
    'ABSENCE', 'SEANCE', 'RELEVE', 'CMU', 'AAH', //
  ];
  const restentAbsorbes = [
    'DOMICILE', 'PRISE', 'MAISON', 'CRECHE', 'PAIX', 'ROSA', 'MOTTE', //
    'COSTA', 'FONTAINE', 'ROCHE', 'BERG', //
  ];
  const debuts = [
    'Dr Paul DE LA',
    'M. Paul VAN DER',
    'Mme Anne DE LA',
    'Mme Anne VAN DER',
    'Patient : Jean DE LA',
  ];

  String plie(String s) => String.fromCharCodes(
        s.toLowerCase().runes.map((c) => switch (String.fromCharCode(c)) {
              'é' || 'è' || 'ê' || 'ë' => 0x65,
              'à' || 'â' => 0x61,
              'î' || 'ï' => 0x69,
              'ô' => 0x6f,
              'ù' || 'û' => 0x75,
              'ç' => 0x63,
              _ => c,
            }),
      );

  Set<String> motsInsee() {
    final mots = <String>{};
    for (final f in const [
      'patronymes_effectifs.tsv.gz',
      'first_names_effectifs.tsv.gz',
      'first_names.txt.gz',
    ]) {
      final octets = File('../ecluse_reference/assets/$f').readAsBytesSync();
      for (final l in const LineSplitter().convert(
        utf8.decode(gzip.decode(octets)),
      )) {
        if (l.isEmpty || l.startsWith('#')) continue;
        mots.add(plie(l.split('\t').first.trim()));
      }
    }
    return mots;
  }

  Future<void> lisibleNomMasque(String texte, String mot) async {
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, contains(mot), reason: r.maskedText);
    expect(r.maskedText, isNot(contains('Paul')), reason: r.maskedText);
    expect(r.maskedText, isNot(contains('Anne')), reason: r.maskedText);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  }

  test('critère INSEE : aucun des onze mots n\'est patronyme ni prénom', () {
    final insee = motsInsee();
    expect(insee, isNotEmpty);
    expect(retires.map(plie).where(insee.contains).toList(), isEmpty);
  });

  test('témoin : les onze mots retirés n\'ont pas de statut de nom ailleurs',
      () {
    // Les mots restés absorbés SONT dans l'INSEE (sauf si une autre liste les
    // couvre) : le test ci-dessus ne serait pas un critère s'il passait pour
    // eux aussi.
    final insee = motsInsee();
    final dedans = restentAbsorbes.map(plie).where(insee.contains).toList()
      ..sort();
    expect(dedans, contains('domicile'));
    expect(dedans, contains('maison'));
  });

  group('étiquette, mot d\'usage ou sigle derrière une particule : lisible',
      () {
    for (final mot in retires) {
      for (final debut in debuts) {
        test('$debut $mot', () => lisibleNomMasque('$debut $mot prévu.', mot));
      }
    }
  });

  group('étiquette suivie de sa donnée : l\'étiquette reste lisible', () {
    for (final (mot, donnee, brut) in const [
      ('PORTABLE', '[TELEPHONE_1]', '07 11 22 33 44'),
      ('MOBILE', '[TELEPHONE_1]', '06 98 76 54 32'),
      ('FAX', '[TELEPHONE_1]', '03 84 00 11 22'),
    ]) {
      for (final debut in debuts) {
        test('$debut $mot $brut', () async {
          final texte = '$debut $mot $brut';
          final r = await Ecluse.redact(texte);
          expect(r.maskedText, contains(mot), reason: r.maskedText);
          expect(r.maskedText, contains(donnee), reason: r.maskedText);
          expect(r.maskedText, isNot(contains(brut)));
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        });
      }
    }
    test('CODE suivi d\'un code postal : le nom est masqué, rien ne fuit',
        () async {
      const texte = 'Mme Anne VAN DER CODE 25000';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains('CODE'), reason: r.maskedText);
      expect(r.maskedText, isNot(contains('Anne')), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  });

  // Principe 0 : ce que `main` masquait derrière une particule reste masqué.
  group('patronymes INSEE derrière une particule : toujours absorbés', () {
    for (final mot in restentAbsorbes) {
      for (final debut in debuts) {
        test('$debut $mot', () async {
          final texte = '$debut $mot prévu.';
          final r = await Ecluse.redact(texte);
          expect(r.maskedText, isNot(contains(mot)), reason: r.maskedText);
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        });
      }
    }
  });

  // Un vrai patronyme à particule composée n'est pas touché par les onze mots.
  group('nom à particule et patronyme inventé : masqué en entier', () {
    for (final nom in const [
      'VAN DER BERGMANN',
      'DE LA TOURNELLE',
      'DU CODEX'
    ]) {
      test(nom, () async {
        final texte = 'Mme Anne $nom prévu.';
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains(nom.split(' ').last)),
            reason: r.maskedText);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });
}

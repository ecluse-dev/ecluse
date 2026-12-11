import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-489 (proposition de B, décision 94) : un nom à particule multiple écrite
/// en capitales n'est plus coupé derrière une civilité ou un libellé (« Mme
/// Anne VAN DER BERG » donnait `[NOM_1] BERG` sur `main`, le patronyme en
/// clair). Noms synthétiques. Chemin mesuré : `Ecluse.redact` puis `restore`
/// (ce que reçoit le LLM). Règle additive (décision 94) : le résultat final ne
/// démasque aucun caractère que `main` masquait.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  const civilites = ['Mme', 'M.', 'Dr', 'Madame', 'Monsieur', 'Patient :'];
  const noms = [
    ('Anne', 'VAN DER BERG', 'BERG'),
    ('Paul', 'VAN DEN BROECK', 'BROECK'),
    ('Anne', 'DE LA TOUR', 'TOUR'),
    ('Paul', 'DE LA FONTAINE', 'FONTAINE'),
    ('Anne', 'VON DER HEYDEN', 'HEYDEN'),
    ('Paul', 'VAN DE VELDE', 'VELDE'),
    ('Claire', 'DE LE FORT', 'FORT'),
  ];

  group('particules multiples en capitales : le patronyme est masqué', () {
    for (final c in civilites) {
      for (final (prenom, nom, patro) in noms) {
        test('$c $prenom $nom', () async {
          final m = await masque('$c $prenom $nom est suivi(e) ici.');
          expect(m, isNot(contains(patro)), reason: m);
          expect(m, isNot(contains(prenom)), reason: m);
          expect(m, isNot(contains('VAN')), reason: m);
          expect(m, isNot(contains('DER')), reason: m);
        });
      }
    }
  });

  group('un mot qui n\'est pas un patronyme n\'est pas absorbé', () {
    for (final (texte, reste) in [
      ('Mme Anne DE retour de congé.', 'retour'),
      ('Mme Anne DE PARIS est arrivée.', 'est arrivée'),
      ('Mme Anne DE.', '.'),
      ('Mme Anne VAN DER, rendez-vous demain.', 'rendez-vous'),
    ]) {
      test(texte, () async {
        final m = await masque(texte);
        expect(m, contains(reste), reason: m);
      });
    }
  });

  group('noms voisins : les deux personnes restent masquées', () {
    for (final texte in [
      'Mme Anne VAN DER BERG et M. Louis Perrin sont suivis.',
      'M. Louis Perrin, Mme Anne VAN DER BERG, 70000 Vesoul',
      'Mme Anne VAN DER BERG\nM. Paul MOREL',
      'Mme Anne VAN DER BERG, Foyer Les Tilleuls, Dr Paul Durand',
    ]) {
      test(texte.replaceAll('\n', ' ⏎ '), () async {
        final m = await masque(texte);
        for (final mot in [
          'BERG', 'Perrin', 'MOREL', 'Durand', 'Tilleuls', 'Anne', 'Paul', //
        ]) {
          expect(m, isNot(contains(mot)), reason: '$mot dans $m');
        }
      });
    }
  });

  // Reprise de #868 (sonde, 10 régressions) : l'adresse électronique collée
  // derrière la particule fusionnait le nom prolongé dans l'entité EMAIL et la
  // civilité passait en clair. Chemin : `Ecluse.redact`, résultat final.
  group('adresse électronique collée : la civilité reste masquée', () {
    for (final texte in [
      'Mme Anne VAN DER BERG.A@exemple.fr',
      'Mme Anne VAN DER BERG@exemple.fr',
      'Mme Anne DE LA MOTTE.P@exemple.fr écrit.',
      'M. Louis Perrin et Mme Anne VAN DER BERG.A@exemple.fr',
      'Mme Anne VAN DER BERG-A@exemple.fr',
      'Mme Anne VAN DER BERG+SOINS@exemple.fr',
      'Mme Anne VAN DER BERG.A@EXEMPLE.FR',
      'Contact Mme Anne VAN DER BERG.A@exemple.fr \u23ce',
      'Mme Anne VAN DER BERG.ANNE@exemple.fr\nM. Paul MOREL',
    ]) {
      test(texte.replaceAll('\n', ' ⏎ '), () async {
        final m = await masque(texte);
        expect(m, isNot(contains('Mme')), reason: m);
        expect(m, isNot(contains('Anne')), reason: m);
        expect(m, isNot(contains('BERG')), reason: m);
        expect(m, isNot(contains('MOTTE')), reason: m);
      });
    }
  });

  group('étiquette ou mot d\'usage derrière une particule : pas absorbé', () {
    for (final (texte, reste) in [
      ('Dr Paul DE LA CONGE prévu.', 'CONGE'),
      ('Dr Paul DE LA NEE prévu.', 'NEE'),
      ('M. Paul VAN DER PRENOM prévu.', 'PRENOM'),
      ('Dr Paul DE LA INSTITUT prévu.', 'INSTITUT'),
      ('M. Paul VAN DER NIR 1 50 03 70 123 456 78', 'NIR [NIR_1]'),
      ("Mme Anne DE LA NOM D'USAGE MOREL", "NOM D'USAGE"),
    ]) {
      test(texte, () async {
        final m = await masque(texte);
        expect(m, contains(reste), reason: m);
      });
    }
  });

  group('additif : tout caractère masqué par le détecteur seul le reste', () {
    for (final texte in [
      'Mme Anne VAN DER BERG est suivie.',
      'Anne VAN DER BERG est suivie.',
      'Mme Anne Van Der Berg est suivie.',
      'Mme Anne DE FABRE et M. LE GALL Pierre.',
      'M. Paul DE LA FONTAINE, Mme Anne DE LA TOUR DU PIN',
    ]) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        final masques = List<bool>.filled(texte.length, false);
        for (final e in r.entities) {
          for (var i = e.start; i < e.end; i++) {
            masques[i] = true;
          }
        }
        for (final e in const NameDetector().detect(texte)) {
          for (var i = e.start; i < e.end; i++) {
            expect(masques[i], isTrue, reason: 'position $i démasquée');
          }
        }
      });
    }
  });

  // 2e reprise de #868 (décision 94) : la règle est additive sur le RÉSULTAT
  // FINAL. Une adresse électronique masquée (« (at) », « [AT] », « (arobase) »,
  // tabulations) ou toute autre entité qui touche l'empan prolongé supprime la
  // prolongation : la sortie est celle de `main`, civilité masquée comprise.
  // Chaque paire est (entrée synthétique, sortie de `main` mesurée avec
  // `Ecluse.redact`).
  group('une entité voisine de l\'empan prolongé : sortie de main', () {
    const paires = <(String, String)>[
      ('Mme Anne VAN DER BERG.A@exemple.fr', '[NOM_1] [EMAIL_1]'),
      ('Mme Anne VAN DER BERG@exemple.fr', '[NOM_1] [EMAIL_1]'),
      ('Mme Anne DE LA MOTTE.P@exemple.fr écrit.', '[NOM_1] [EMAIL_1] écrit.'),
      (
        'M. Louis Perrin et Mme Anne VAN DER BERG.A@exemple.fr',
        '[NOM_1] et [NOM_2] [EMAIL_1]'
      ),
      ('Mme Anne VAN DER BERG-A@exemple.fr', '[NOM_1] [EMAIL_1]'),
      ('Mme Anne VAN DER BERG+SOINS@exemple.fr', '[NOM_1] [EMAIL_1]'),
      ('Mme Anne VAN DER BERG.A@EXEMPLE.FR', '[NOM_1] [EMAIL_1]'),
      (
        'Contact Mme Anne VAN DER BERG.A@exemple.fr \n',
        'Contact [NOM_1] [EMAIL_1] \n'
      ),
      (
        'Mme Anne VAN DER BERG.ANNE@exemple.fr\nM. Paul MOREL',
        '[NOM_1] [EMAIL_1]\n[NOM_2]'
      ),
      (
        'Mme Anne VAN DER BERG.A(at)exemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'Mme Anne VAN DER BERG.A [at] exemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'Mme Anne VAN DER BERG.A (arobase) exemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'Mme Anne VAN DER BERG.A[AT]exemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'Mme Anne VAN DER BERG.A (AT) exemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'Mme Anne VAN DER BERG.A\t[at]\texemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'Mme Anne DE LA BERG.A(at)exemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'Mme Anne DE LA BERG.A [at] exemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'Mme Anne DE LA BERG.A (arobase) exemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'Mme Anne DE LA BERG.A[AT]exemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'Mme Anne DE LA BERG.A (AT) exemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'Mme Anne DE LA BERG.A\t[at]\texemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'M. Paul VAN DER BERG.A(at)exemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'M. Paul VAN DER BERG.A [at] exemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'M. Paul VAN DER BERG.A (arobase) exemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'M. Paul VAN DER BERG.A[AT]exemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'M. Paul VAN DER BERG.A (AT) exemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'M. Paul VAN DER BERG.A\t[at]\texemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'Madame Anne DE LA BERG.A(at)exemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'Madame Anne DE LA BERG.A [at] exemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'Madame Anne DE LA BERG.A (arobase) exemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'Madame Anne DE LA BERG.A[AT]exemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'Madame Anne DE LA BERG.A (AT) exemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      (
        'Madame Anne DE LA BERG.A\t[at]\texemple.fr écrit.',
        '[NOM_1] [EMAIL_1] écrit.'
      ),
      ('Mme Anne VAN DER BERG [at] exemple.fr', '[NOM_1] [EMAIL_1]'),
      ('Mme Anne VAN DER BERG(at)exemple.fr', '[NOM_1] [EMAIL_1]'),
      ('Mme Anne VAN DER BERG (arobase) exemple.fr', '[NOM_1] [EMAIL_1]'),
      ('Mme Anne VAN DER BERG.A (at) EXEMPLE.FR\n', '[NOM_1] [EMAIL_1]\n'),
      ('Mlle Anne DE LA BERG.A(at)exemple.fr', '[NOM_1] [EMAIL_1]'),
      ('Monsieur Paul VAN DER BERG[at]exemple.fr', '[NOM_1] [EMAIL_1]'),
      (
        'Mme Anne VAN DER BERG.A@exemple.fr et Mme Eva DE LA ROSA.E(at)exemple.fr',
        '[NOM_1] [EMAIL_1] et [NOM_2] [EMAIL_2]'
      ),
    ];
    for (final (texte, attendu) in paires) {
      test(texte.replaceAll('\n', '⏎').replaceAll('\t', '⇥'), () async {
        final m = await masque(texte);
        expect(m, attendu);
      });
    }
  });

  group('adresse électronique masquée : la civilité reste masquée', () {
    const civilitesCourtes = ['Mme', 'M.', 'Madame', 'Monsieur', 'Mlle'];
    const formes = [
      '.A(at)exemple.fr',
      '.A [at] exemple.fr',
      '.A (arobase) exemple.fr',
      '.A[AT]exemple.fr',
      '.A (AT) exemple.fr',
      '.A\t[at]\texemple.fr',
      '(at)exemple.fr',
      ' [at] exemple.fr',
      '@exemple.fr',
    ];
    for (final c in civilitesCourtes) {
      for (final forme in formes) {
        test('$c Anne VAN DER BERG$forme', () async {
          final texte = '$c Anne VAN DER BERG$forme écrit.';
          final m = await masque(texte);
          expect(m, isNot(contains(c)), reason: m);
          expect(m, isNot(contains('Anne')), reason: m);
          expect(m, contains('[EMAIL_'), reason: m);
        });
      }
    }
  });

  group('sans entité voisine, la prolongation reste appliquée', () {
    for (final (texte, patro) in [
      ('Mme Anne VAN DER BERG écrit.', 'BERG'),
      ('M. Paul DE LA TOUR, 03 84 00 00 00.', 'TOUR'),
      ('Mme Anne VAN DER BERG. Courriel : a.b@exemple.fr', 'BERG'),
    ]) {
      test(texte, () async {
        final m = await masque(texte);
        expect(m, isNot(contains(patro)), reason: m);
      });
    }
  });
}

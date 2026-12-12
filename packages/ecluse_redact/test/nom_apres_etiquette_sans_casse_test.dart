import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-568 : le nom qui suit « nom », « prénom », « patient » ou « résident »
/// dans un texte SANS CASSE restait en clair (sonde de #946, famille
/// « étiquettes » : 80 / 80 en minuscules, 55 / 80 en capitales ; l'étiquette,
/// elle, était masquée, avalée par un nom d'établissement). Règle de forme qui
/// AJOUTE du masquage, additive au niveau du résultat final, réservée aux
/// textes sans casse (minuscules, casse de phrase, capitales) : un texte en
/// casse ordinaire garde la lecture de `main`.
///
/// Chemin testé : `Ecluse.redact` (ce que reçoit le LLM). Noms inventés ;
/// aucune donnée réelle. ⍽ = espace insécable.
void main() {
  const etiquettes = ['nom', 'prénom', 'patient', 'résident'];
  const noms = [
    'ferrandou',
    'marcelin',
    'vauthier',
    'bourgeois',
    'girardot',
    'vuillemin',
    'odile',
  ];
  const gabarits = [
    'le foyer entre loue et {e} {n}.',
    'elle vit au foyer les cèdres {e} {n}.',
    'le {e} {n} est suivi depuis mars.',
  ];

  String remplit(String g, String e, String n) =>
      g.replaceAll('{e}', e).replaceAll('{n}', n);

  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  group('au moins 20 témoins par étiquette masquent le nom', () {
    for (final e in etiquettes) {
      for (final g in gabarits) {
        for (final n in noms) {
          final t = remplit(g, e, n);
          test('minuscules : $t', () async {
            expect(await masque(t), isNot(contains(n)));
          });
          test('capitales : ${t.toUpperCase()}', () async {
            expect(await masque(t.toUpperCase()),
                isNot(contains(n.toUpperCase())));
          });
        }
      }
    }
  });

  group('un nom de deux mots est masqué en entier', () {
    for (final e in etiquettes) {
      for (final (a, b) in [
        ('marcelin', 'ferrandou'),
        ('vauthier', 'girardot'),
        ('odile', 'vuillemin'),
        ('bourgeois', 'perrin'),
      ]) {
        test('$e $a $b', () async {
          final m = await masque('le $e $a $b est suivi depuis mars.');
          expect(m, isNot(contains(a)));
          expect(m, isNot(contains(b)));
          expect(m, contains('depuis mars'));
          final c = await masque('LE ${e.toUpperCase()} ${a.toUpperCase()} '
              '${b.toUpperCase()} EST SUIVI DEPUIS MARS.');
          expect(c, isNot(contains(b.toUpperCase())));
        });
      }
    }
    test('le second mot n\'est pas un verbe, un état ni un mot outil',
        () async {
      for (final mot in ['est', 'agité', 'depuis', 'de', 'suivi']) {
        final m = await masque('le patient marcelin $mot hier.');
        expect(m, contains(mot), reason: mot);
      }
    });
  });

  group('forme avec deux-points et casse de phrase', () {
    for (final e in etiquettes) {
      test('$e : ferrandou', () async {
        expect(await masque('le $e : ferrandou est suivi depuis mars.'),
            isNot(contains('ferrandou')));
        expect(await masque('Le $e : ferrandou est suivi depuis mars.'),
            isNot(contains('ferrandou')));
        expect(await masque('LE ${e.toUpperCase()} : FERRANDOU EST SUIVI.'),
            isNot(contains('FERRANDOU')));
      });
    }
    test('étiquette en début de ligne, puis une date de naissance', () async {
      final m = await masque('nom ferrandou, né le 12/03/1950.');
      expect(m, isNot(contains('ferrandou')));
      expect(m, contains('[DATE_NAISSANCE'));
    });
    test('sans accent : prenom, resident', () async {
      expect(await masque('le prenom marcelin est suivi.'),
          isNot(contains('marcelin')));
      expect(await masque('la residente vauthier est suivie.'),
          isNot(contains('vauthier')));
    });
  });

  group('ce que la règle ne masque pas (mots outils, verbes, états)', () {
    const apres = [
      'est',
      'a',
      'de',
      'du',
      'la',
      'et',
      'en',
      'sur',
      'dans',
      'qui',
      'que',
      'ne',
      'sa',
      'son',
      'ses',
      'avec',
      'pour',
      'par',
      'au',
      'aux',
      'ce',
      'cette',
      'se',
      'vit',
      'dort',
      'mange',
      'refuse',
      'accepte',
      'sera',
      'était',
      'suivi',
      'agité',
      'handicapé',
      'malade',
      'absent',
      'sera',
      'aura',
      'fut',
      'soit',
      'venu',
      'parti',
      'entré',
    ];
    for (final e in etiquettes) {
      test('« $e » + mot courant : rien de plus que main', () async {
        for (final mot in apres) {
          final r = await Ecluse.redact('le $e $mot depuis mars.');
          expect(r.maskedText, contains(mot), reason: '$e $mot');
        }
      });
    }
    test('étiquettes qui se suivent (en-tête de formulaire)', () async {
      final r = await Ecluse.redact('nom prénom date de naissance adresse.');
      expect(r.maskedText, contains('prénom'));
      expect(r.maskedText, contains('date'));
    });
    test('chiffre ou ponctuation après l\'étiquette', () async {
      for (final t in [
        'le patient 12 est suivi.',
        'résident : oui.',
        'nom : .',
        'le patient, suivi depuis mars.',
      ]) {
        final r = await Ecluse.redact(t);
        expect(r.maskedText, isNot(contains('[NOM')), reason: t);
      }
    });
  });

  group('casse ordinaire : lecture de main inchangée', () {
    test('une majuscule hors début de phrase désactive la règle', () async {
      final t = 'Elle a vu le patient marcelin à Paris hier.';
      final r = await Ecluse.redact(t);
      expect(r.maskedText, contains('marcelin'));
    });
  });

  group('voisins : aucun nom, établissement ou code postal en clair', () {
    final phrases = <String, List<String>>{
      'le foyer entre loue et nom ferrandou, mme perrin, 25000 besançon.': [
        'ferrandou',
        'perrin',
        '25000',
      ],
      'm. girardot suit le patient marcelin au foyer les cèdres.': [
        'girardot',
        'marcelin',
        'cèdres',
      ],
      'LE DR VUILLEMIN SUIT LE RÉSIDENT VAUTHIER, 25000 BESANÇON.': [
        'VUILLEMIN',
        'VAUTHIER',
        '25000',
      ],
      'prénom odile, nom ferrandou, née le 12/03/1950.': [
        'odile',
        'ferrandou',
        '12/03/1950',
      ],
      'elle vit au foyer les cèdres résident vauthier, dr vuillemin.': [
        'vauthier',
        'vuillemin',
        'cèdres',
      ],
    };
    for (final e in phrases.entries) {
      test(e.key, () async {
        final m = await masque(e.key);
        for (final secret in e.value) {
          expect(m, isNot(contains(secret)), reason: secret);
        }
      });
    }
  });

  group('additivité du résultat final', () {
    Future<List<bool>> couverture(String texte) async {
      final entites = await Ecluse.detect(texte);
      final c = List<bool>.filled(texte.length, false);
      for (final e in entites) {
        for (var i = e.start; i < e.end; i++) {
          c[i] = true;
        }
      }
      return c;
    }

    Future<void> verifie(String texte) async {
      NameDetector.regleEtiquetteActive = false;
      final main = await couverture(texte);
      NameDetector.regleEtiquetteActive = true;
      final tete = await couverture(texte);
      for (var i = 0; i < texte.length; i++) {
        expect(!main[i] || tete[i], isTrue,
            reason: 'position $i démasquée : $texte');
      }
      final entites = await Ecluse.detect(texte);
      for (var i = 1; i < entites.length; i++) {
        expect(entites[i].start >= entites[i - 1].end, isTrue,
            reason: 'chevauchement : $texte');
      }
    }

    tearDown(() => NameDetector.regleEtiquetteActive = true);

    test('600 textes mélangés, graine fixe', () async {
      var s = 20261212;
      int suivant(int n) {
        s = (s * 1103515245 + 12345) & 0x7fffffff;
        return s % n;
      }

      const types = ['foyer', 'résidence', 'clinique', 'ehpad', 'institut'];
      const paires = [('loue', 'doubs'), ('seille', 'brenne')];
      const prenoms = ['marie', 'jean', 'camille', 'lucas'];
      for (var k = 0; k < 600; k++) {
        final e = etiquettes[suivant(etiquettes.length)];
        final n = noms[suivant(noms.length)];
        final p = prenoms[suivant(prenoms.length)];
        final t = types[suivant(types.length)];
        final (x, y) = paires[suivant(paires.length)];
        final gab = [
          'le $t entre $x et $e $n.',
          'elle vit au $t les cèdres $e $n, dr $n.',
          'm. $n suit mme $p $n, $e $n, 25000 besançon.',
          '$e : $n, $p $n, né le 12/03/1950, tél 06 11 22 33 44.',
          'le $e $n est à $t $x, avec madame $n.',
          'le $e $p $n est suivi.',
        ];
        var texte = gab[suivant(gab.length)];
        if (suivant(2) == 1) texte = texte.toUpperCase();
        await verifie(texte);
      }
    });
  });

  test('entités rendues : type nom, jamais l\'étiquette', () async {
    final t = 'le patient marcelin est suivi depuis mars.';
    final e = (await Ecluse.detect(t)).where((e) => e.type == EntityType.nom);
    expect(e.map((x) => t.substring(x.start, x.end)), contains('marcelin'));
    expect(e.map((x) => t.substring(x.start, x.end)),
        isNot(contains('patient marcelin')));
  });
}

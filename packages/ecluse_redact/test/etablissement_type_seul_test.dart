import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Type d'établissement seul, suivi d'un mot du récit (P2-522) : « au foyer
/// après la sortie » était lu comme un nom d'établissement quand
/// `MinusculesRecapitaliseDetector` capitalisait le texte (« Foyer Après la
/// Sortie »). Mesure de départ (`temoin_sans_nom` de P2-478, `Ecluse.redact`) :
/// 9 documents sur 30 masqués à tort ; après la règle, 4 sur 30 : les quatre
/// restants suivent le type d'un jour de la semaine (« dans la résidence
/// jeudi »), mot qui figure au fichier des noms de l'Insee (336 naissances) et
/// reste donc masqué (voir le dernier groupe).
///
/// Phrases synthétiques, noms fictifs, aucune donnée réelle.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  /// Mots du fichier de l'Insee (noms ou prénoms), sans accent, en majuscules,
  /// lus dans les actifs du dépôt : la vérification que la fiche impose avant
  /// tout mot démasqué.
  Set<String> lis(String fichier) {
    final f = File('../ecluse_reference/assets/$fichier');
    final lignes = utf8.decode(gzip.decode(f.readAsBytesSync())).split('\n');
    return {
      for (final l in lignes)
        if (l.isNotEmpty && !l.startsWith('#')) l.split('\t').first,
    };
  }

  String sansAccent(String s) {
    const de = 'àâäéèêëîïôöùûüç';
    const vers = 'aaaeeeeiioouuuc';
    final b = StringBuffer();
    for (final c in s.toLowerCase().split('')) {
      final i = de.indexOf(c);
      b.write(i >= 0 ? vers[i] : c);
    }
    return b.toString().toUpperCase();
  }

  group('les mots coupés ne sont ni un nom ni un prénom de l\'Insee', () {
    // Même liste que `_motsHorsNomApresType` (privée) : si elle s'élargit, ce
    // test doit s'élargir avec elle, et la vérification se refait.
    const mots = [
      'après', 'avant', 'avec', 'chez', 'ensuite', 'hier', 'malgré', 'hormis',
      'entre', //
    ];
    final noms = lis('patronymes_effectifs.tsv.gz');
    final prenoms = lis('first_names_effectifs.tsv.gz');
    test('fichiers lus', () {
      expect(noms.length, greaterThan(100000));
      expect(prenoms.length, greaterThan(10000));
    });
    for (final m in mots) {
      test(m, () {
        expect(noms, isNot(contains(sansAccent(m))));
        expect(prenoms, isNot(contains(sansAccent(m))));
      });
    }
  });

  group('type seul suivi d\'un mot du récit : plus de jeton', () {
    const types = ['foyer', 'clinique', 'résidence', 'maison de retraite'];
    const suites = [
      'après la sortie.',
      'avant la sortie de l\'hôpital.',
      'avec sa famille.',
      'hier soir.',
    ];
    for (final t in types) {
      for (final s in suites) {
        final phrase = 'Orientation vers le $t $s';
        test(phrase, () async {
          expect(await masque(phrase), phrase);
        });
      }
    }
    test('les phrases de la fiche', () async {
      for (final p in [
        'Il est resté au foyer après la sortie.',
        'Orientation vers la clinique après la sortie de l\'hôpital.',
        'Elle rentre au foyer après la sortie.',
      ]) {
        expect(await masque(p), p);
      }
    });
  });

  group('un nom d\'établissement reste masqué, coupé ou non', () {
    final cas = <String, String>{
      'Elle rentre au foyer Les Tilleuls après la sortie.':
          'Elle rentre au [ETABLISSEMENT_1] après la sortie.',
      'Orientation vers la clinique Pasteur après la sortie de l\'hôpital.':
          'Orientation vers la [ETABLISSEMENT_1] après la sortie de l\'hôpital.',
      'Retour au Foyer Les Tilleuls avant midi.':
          'Retour au [ETABLISSEMENT_1] avant midi.',
    };
    cas.forEach((texte, attendu) {
      test(texte, () async {
        final sortie = await masque(texte);
        expect(sortie, isNot(contains('Tilleuls')));
        expect(sortie, isNot(contains('Pasteur')));
        expect(sortie, attendu);
      });
    });
  });

  group('invariant : une donnée personnelle voisine ne passe jamais en clair',
      () {
    // Phrases où le type, le mot coupé et une donnée personnelle se touchent.
    // Chaque donnée DOIT disparaître du texte masqué (jeton quelconque).
    final cas = <(String, List<String>)>[
      ('Mme Claire Varenne est revenue au foyer après la sortie.', ['Varenne']),
      ('Il est resté au foyer après Marc Dupont.', ['Dupont']),
      ('Au foyer après la sortie, Julien Carnot a rappelé.', ['Carnot']),
      ('Retour au foyer avec Nadia Verdot ce soir.', ['Verdot']),
      ('Adresse : foyer après 12 rue des Lilas, 70000 Vesoul.', ['Lilas']),
      (
        'Orientation vers la clinique après le 03/04/1950, tél 06 12 34 56 78.',
        ['06 12 34 56 78']
      ),
      (
        'La résidence après la sortie : Hélène Lorane (hlorane@exemple.invalid).',
        ['Lorane', 'hlorane@exemple.invalid']
      ),
      (
        'Au foyer Les Tilleuls après la sortie, Léa Dalot, née le 12/05/1980.',
        ['Tilleuls', 'Dalot']
      ),
      (
        'Foyer après la sortie, M. Paul Ferrand, 3 avenue de la Gare, 25000 '
            'Besançon.',
        ['Ferrand', 'Gare']
      ),
      ('Retour à la clinique chez Sophie Talard demain.', ['Talard']),
      (
        'Entre le foyer et la clinique, Camille Dumas a changé de service.',
        ['Dumas']
      ),
      ('Hier, au foyer, Louis Garnier a signé après la sortie.', ['Garnier']),
      ('Mme Marie Colin vit au foyer Bellevue après la sortie.', ['Colin']),
      (
        'Elle est au foyer avant Marc Belier, patient de la clinique.',
        ['Belier']
      ),
      ('Au foyer après la sortie : NIR 2 86 03 25 123 456 79.', ['123 456']),
    ];
    for (final (texte, donnees) in cas) {
      test(texte, () async {
        final sortie = await masque(texte);
        for (final d in donnees) {
          expect(sortie, isNot(contains(d)), reason: sortie);
        }
      });
    }
  });

  group('limite : un mot présent au fichier de l\'Insee reste masqué', () {
    test('jour de la semaine après le type (fichier des noms : « jeudi »)',
        () async {
      // Ce n'est pas un nom d'établissement, mais « Jeudi » est un patronyme :
      // dans le doute on masque (fiche P2-522, `LIMITES.md`).
      final sortie = await masque('Réunion de synthèse prévue dans la '
          'résidence jeudi.');
      expect(sortie, contains('[ETABLISSEMENT_1]'));
    });
  });

  group(
      'reprise 1/5 de #893 : un nom propre portant un mot de la liste reste '
      'masqué', () {
    // Les 55 régressions de la sonde de #893 (noms d'établissement inventés,
    // chemin `Ecluse.redact`) : le mot de la liste, écrit avec une majuscule
    // ou en capitales, fait partie du nom. Un mot du nom ne doit jamais
    // rester en clair.
    final cas = <(String, List<String>)>[];
    const noms = [
      'Chez Nous', 'Entre Deux Lacs', 'Avec Vous', 'Entre Deux Rives',
      'Chez Soi', 'Hormis Rien', 'Avant Monts', 'Entre Loue et Doubs',
      'Après la Pluie', 'Malgré Tout', 'Ensuite Ailleurs', 'Hier Encore', //
    ];
    for (final n in noms) {
      // « Loue et Doubs » : `main` laisse déjà « et Doubs » en clair (hors de
      // cette tâche, signalé dans la PR) ; on ne vérifie que le début du nom.
      final mots = n
          .split(' ')
          .where((m) => m != 'et' && m != 'la' && m != 'Doubs')
          .toList();
      cas.add((
        'Mme Odile Marvejol réside à la Maison de retraite $n.',
        [...mots, 'Marvejol']
      ));
      // `main` ne masque pas « RÉSIDENCE CHEZ NOUS / AVEC VOUS / CHEZ SOI » en
      // capitales (mots usuels, avant et après la règle) : hors de la sonde.
      if (!['Chez Nous', 'Avec Vous', 'Chez Soi'].contains(n)) {
        cas.add(('RÉSIDENCE ${n.toUpperCase()} – entrée le 12/03/2024', mots));
      }
    }
    const milieux = [
      'Les Jardins Avant Seine', 'Les Tilleuls Entre Lacs', 'du Parc Avec Vue',
      'Saint-Joseph Hormis', 'La Source Chez Nous', 'Bellevue Entre Monts', //
    ];
    for (final m in milieux) {
      final mots = m.split(' ').where((w) => w.length > 3).toList();
      cas.add(('Elle vit au Foyer $m depuis mars.', mots));
      cas.add(('Orientation vers la Clinique $m.', mots));
    }
    cas.add((
      'Admission au Foyer\u00A0Entre\u00A0Nous Autres ce jour.',
      ['Entre'] // « Nous Autres » : déjà en clair sur main
    ));
    for (final t in ['EHPAD', 'MAS', 'Hôpital', 'IME', 'ESAT']) {
      for (final n in [
        'CHEZ NOUS',
        'ENTRE DEUX LACS',
        'AVANT MONTS',
        'LES JARDINS AVANT SEINE'
      ]) {
        final nom = t == 'Hôpital'
            ? n
                .split(' ')
                .map((w) => w[0] + w.substring(1).toLowerCase())
                .join(' ')
            : n;
        cas.add((
          'M. Gaston Pelletard est hébergé à l\'$t $nom.',
          [...nom.split(' ').where((w) => w.length > 3), 'Pelletard']
        ));
      }
    }
    cas.add((
      'Résidence Les Jardins Avant Seine\nMme Lise ARDOIN, chambre 4',
      ['Jardins', 'Avant', 'Seine', 'ARDOIN']
    ));
    test('nombre de cas', () => expect(cas.length, greaterThanOrEqualTo(55)));
    for (final (texte, interdits) in cas) {
      test(texte.replaceAll('\n', ' / '), () async {
        final sortie = await masque(texte);
        for (final m in interdits) {
          expect(sortie, isNot(contains(m)), reason: sortie);
        }
        expect(sortie, contains('[ETABLISSEMENT_'));
      });
    }
  });

  group('texte sans majuscule : un nom propre en minuscules reste masqué', () {
    // Un texte sans majuscule ne dit pas si « chez nous » est un nom : la
    // règle ne coupe que devant une suite de récit de la liste fermée. Ces
    // phrases sont masquées comme sur `main` (reprise 1/5 de #893).
    const cas = <(String, String)>[
      ('Il est hébergé au foyer entre deux lacs depuis mars.', 'lacs'),
      ('elle vit au foyer avant seine depuis mars', 'seine'),
      ('Elle vit à la résidence après la pluie depuis mars.', 'pluie'),
      ('Il vit à la clinique malgré tout depuis mars.', 'tout'),
      ('Il vit au foyer hormis rien depuis mars.', 'rien'),
    ];
    for (final (texte, mot) in cas) {
      test(texte, () async {
        final sortie = await masque(texte);
        expect(sortie, isNot(contains(mot)), reason: sortie);
        expect(sortie, contains('[ETABLISSEMENT_'));
      });
    }
  });

  group('propriété (graine fixe) : la règle n\'ôte que du récit en minuscules',
      () {
    // Pour chaque texte tiré : `detectEcrit(texte, MAJUSCULES)` ne voit jamais
    // un mot du récit (le cas de `main`, octet pour octet) ; la lecture avec la
    // règle doit masquer tout ce que `main` masque, SAUF la queue qui part d'un
    // mot de la liste écrit en minuscules. Sans un tel mot, les deux lectures
    // sont identiques.
    const types = [
      'Foyer',
      'Clinique',
      'Résidence',
      'EHPAD',
      'Maison de retraite',
      'Hôpital',
      'IME',
      'ESAT',
      'MAS',
      'foyer',
      'clinique'
    ];
    const horsNom = [
      'Après',
      'Avant',
      'Avec',
      'Chez',
      'Ensuite',
      'Hier',
      'Malgré',
      'Hormis',
      'Entre'
    ];
    const autres = [
      'Les',
      'Jardins',
      'Bellevue',
      'Nous',
      'Lacs',
      'Seine',
      'la',
      'sortie',
      'Saint-Joseph',
      'du',
      'Parc',
      'Monts',
      'Vue',
      'Rives'
    ];
    const avant = [
      'Il est resté au',
      'Mme Odile Marvejol vit à la',
      'Retour vers le',
      'Orientation vers la',
      ''
    ];
    const apres = ['.', ' depuis mars.', ', M. Paul Ferrand.', ' ce soir.', ''];
    final alea = Random(522);
    String choisir(List<String> l) => l[alea.nextInt(l.length)];

    Set<int> couverts(List<DetectedEntity> es) => {
          for (final e in es)
            for (var i = e.start; i < e.end; i++) i
        };

    test('800 textes tirés', () {
      var avecMotMinuscule = 0;
      for (var n = 0; n < 800; n++) {
        final corps = <String>[choisir(types)];
        for (var k = alea.nextInt(5) + 1; k > 0; k--) {
          var m = alea.nextInt(3) == 0 ? choisir(horsNom) : choisir(autres);
          final variante = alea.nextInt(4);
          if (variante == 1) m = m.toLowerCase();
          if (variante == 2) m = m.toUpperCase();
          corps.add(m);
        }
        final texte =
            '${choisir(avant)} ${corps.join(' ')}${choisir(apres)}'.trim();
        final regle = const EtablissementDetector().detect(texte);
        final main = const EtablissementDetector()
            .detectEcrit(texte, texte.toUpperCase());
        final cr = couverts(regle);
        final cm = couverts(main);
        // Début de chaque mot de la liste écrit en minuscules.
        final minuscules = <int>[];
        for (final m
            in RegExp(r"[\p{L}'’-]+", unicode: true).allMatches(texte)) {
          final w = m.group(0)!;
          if (horsNom.any((h) => h.toLowerCase() == w)) minuscules.add(m.start);
        }
        if (minuscules.isEmpty) {
          expect(regle.map((e) => (e.start, e.end)).toList(),
              main.map((e) => (e.start, e.end)).toList(),
              reason: 'texte n° $n');
          continue;
        }
        avecMotMinuscule++;
        for (final i in cm) {
          if (cr.contains(i)) continue;
          // Retiré : doit être à partir d'un mot de la liste écrit en
          // minuscules, dans la même entité de `main`.
          final e = main.firstWhere((e) => e.start <= i && i < e.end);
          expect(minuscules.any((p) => p > e.start && p <= i), isTrue,
              reason: 'texte n° $n : caractère $i retiré sans mot du récit');
        }
        // La règle n'ajoute jamais de masquage.
        expect(cr.difference(cm), isEmpty, reason: 'texte n° $n');
      }
      expect(avecMotMinuscule, greaterThan(50));
    });
  });
}

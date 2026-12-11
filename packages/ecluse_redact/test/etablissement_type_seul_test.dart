import 'dart:convert';
import 'dart:io';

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
}

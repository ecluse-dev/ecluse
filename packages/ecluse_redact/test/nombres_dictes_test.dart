import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// Nombres dictés en lettres (P2-267, `agent/specs/P2-155.md`, décisions du
/// 23 novembre 2026). Identifiants **synthétiques**, clés calculées ici.
///
/// Ce que ces tests tiennent : un identifiant dicté en toutes lettres est
/// masqué en entier, aux bornes des mots ; le texte n'est jamais réécrit ; un
/// mot-nombre isolé ou une suite courte ne déclenche rien ; une suite longue
/// que rien ne valide est signalée sans valeur ; sans suite de mots-nombres,
/// le résultat est celui d'avant.

const _unites = [
  'zéro',
  'un',
  'deux',
  'trois',
  'quatre',
  'cinq',
  'six',
  'sept',
  'huit',
  'neuf',
  'dix',
  'onze',
  'douze',
  'treize',
  'quatorze',
  'quinze',
  'seize',
];

/// Chiffre par chiffre : « un neuf trois… ».
String chiffreParChiffre(String chiffres) =>
    chiffres.split('').map((c) => _unites[int.parse(c)]).join(' ');

/// Nombre de 0 à 99, orthographe traditionnelle, [regional] pour « septante ».
String moinsDeCent(int n, {bool regional = false, bool traits = true}) {
  final sep = traits ? '-' : ' ';
  if (n <= 16) return _unites[n];
  if (n < 20) return 'dix$sep${_unites[n - 10]}';
  const dizaines = {
    2: 'vingt',
    3: 'trente',
    4: 'quarante',
    5: 'cinquante',
    6: 'soixante'
  };
  final d = n ~/ 10, u = n % 10;
  if (dizaines.containsKey(d)) {
    if (u == 0) return dizaines[d]!;
    if (u == 1) return '${dizaines[d]} et un';
    return '${dizaines[d]}$sep${_unites[u]}';
  }
  if (regional) {
    final tete = {7: 'septante', 8: 'huitante', 9: 'nonante'}[d]!;
    if (u == 0) return tete;
    return u == 1 ? '$tete et un' : '$tete$sep${_unites[u]}';
  }
  if (d == 7) {
    return u == 1
        ? 'soixante et onze'
        : 'soixante$sep${moinsDeCent(10 + u, traits: traits)}';
  }
  if (d == 8) {
    return u == 0 ? 'quatre${sep}vingts' : 'quatre${sep}vingt$sep${_unites[u]}';
  }
  return 'quatre${sep}vingt$sep${moinsDeCent(10 + u, traits: traits)}';
}

/// Par paires, « zéro » dit pour chaque zéro de tête.
String parPaires(String chiffres, {bool regional = false, bool traits = true}) {
  final mots = <String>[];
  for (var i = 0; i < chiffres.length; i += 2) {
    var m = chiffres.substring(i, i + 2 > chiffres.length ? null : i + 2);
    while (m.length > 1 && m.startsWith('0')) {
      mots.add('zéro');
      m = m.substring(1);
    }
    mots.add(moinsDeCent(int.parse(m), regional: regional, traits: traits));
  }
  return mots.join(' ');
}

String cleNir(String treize) {
  final n = BigInt.parse(treize);
  return (97 - (n % BigInt.from(97)).toInt()).toString().padLeft(2, '0');
}

bool luhn(String s) {
  var somme = 0;
  var double = false;
  for (var i = s.length - 1; i >= 0; i--) {
    var d = int.parse(s[i]);
    if (double) {
      d *= 2;
      if (d > 9) d -= 9;
    }
    somme += d;
    double = !double;
  }
  return somme % 10 == 0;
}

String rpps(String dixDebut) {
  for (var c = 0; c < 10; c++) {
    final s = '$dixDebut$c';
    if (luhn(s)) return s;
  }
  throw StateError('aucune clé');
}

String cleIban(String bban) {
  // Clé = 98 - (BBAN suivi de « FR00 » en chiffres, lettres A=10…Z=35) mod 97.
  final b = StringBuffer();
  for (final c in '${bban}FR00'.split('')) {
    final u = c.codeUnitAt(0);
    b.write(u >= 0x41 && u <= 0x5A ? (u - 0x41 + 10).toString() : c);
  }
  final reste = BigInt.parse(b.toString()) % BigInt.from(97);
  return (98 - reste.toInt()).toString().padLeft(2, '0');
}

void main() {
  // NIR synthétique : 1 86 05 75 123 456 + clé.
  final nirCorps = '1860575123456';
  final nir = '$nirCorps${cleNir(nirCorps)}';
  final nirRpps = rpps('1234567890');

  Future<RedactResult> masque(String t) => Ecluse.redact(t);

  group('un identifiant dicté est masqué en entier', () {
    test('NIR chiffre par chiffre derrière « nir »', () async {
      final dit = chiffreParChiffre(nir);
      final t = 'le nir est $dit et le dossier suit';
      final r = await masque(t);
      expect(r.maskedText, 'le nir est [NIR_1] et le dossier suit');
      expect(r.entities.single.type, EntityType.nir);
      // Aux bornes des mots : début du premier, fin du dernier.
      final e = r.entities.single;
      expect(t.substring(e.start, e.end), dit);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    });

    test('NIR par groupes de la forme écrite, sans trait d\'union', () async {
      final groupes = [
        nir.substring(0, 1),
        nir.substring(1, 3),
        nir.substring(3, 5),
        nir.substring(5, 7),
        nir.substring(7, 10),
        nir.substring(10, 13),
        nir.substring(13, 15),
      ];
      final dit = groupes
          .map((g) => g.length <= 2
              ? parPaires(g, traits: false)
              : '${chiffreParChiffre(g.substring(0, 1))} ${parPaires(g.substring(1), traits: false)}')
          .join(' ');
      final t = 'numéro de sécu $dit.';
      final r = await masque(t);
      expect(r.entities.where((e) => e.type == EntityType.nir), hasLength(1));
      expect(r.maskedText.contains('[NIR_1]'), isTrue);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    });

    test('variantes régionales « septante », « huitante », « nonante »',
        () async {
      final dit = parPaires(nir, regional: true);
      final r = await masque('nir : $dit');
      expect(r.entities.single.type, EntityType.nir);
      expect(r.maskedText, 'nir : [NIR_1]');
    });

    test('« double » et « triple » répètent le chiffre suivant', () async {
      // 1 22 .. : on construit un NIR dont certains chiffres se répètent.
      final corps = '2111004444555';
      final n = '$corps${cleNir(corps)}';
      final mots = <String>[];
      var i = 0;
      while (i < n.length) {
        var j = i;
        while (j < n.length && n[j] == n[i]) {
          j++;
        }
        var reste = j - i;
        while (reste > 0) {
          if (reste >= 3) {
            mots.addAll(['triple', _unites[int.parse(n[i])]]);
            reste -= 3;
          } else if (reste == 2) {
            mots.addAll(['double', _unites[int.parse(n[i])]]);
            reste -= 2;
          } else {
            mots.add(_unites[int.parse(n[i])]);
            reste -= 1;
          }
        }
        i = j;
      }
      final r = await masque('nir ${mots.join(' ')} vérifié');
      expect(r.entities.single.type, EntityType.nir);
      expect(r.maskedText, 'nir [NIR_1] vérifié');
    });

    test('le zéro dit « o »', () async {
      final dit = chiffreParChiffre(nir).replaceAll('zéro', 'o');
      final r = await masque('nir $dit');
      expect(r.entities.single.type, EntityType.nir);
    });

    test('IBAN : « fr » collé aux chiffres, lettre épelée dans le compte',
        () async {
      const bban = '3000600001' '12345A67890' '55';
      final cle = cleIban(bban);
      final avant = '$cle${bban.substring(0, 15)}';
      final apres = bban.substring(16);
      final dit = 'fr ${parPaires(avant)} a ${parPaires(apres)}';
      final t = 'merci de régler sur l\'iban $dit avant vendredi';
      final r = await masque(t);
      expect(r.entities.where((e) => e.type == EntityType.iban), hasLength(1));
      expect(r.maskedText, contains('[IBAN_1]'));
      expect(r.maskedText, endsWith('avant vendredi'));
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    });

    test('RPPS derrière « rpps » seulement', () async {
      final dit = chiffreParChiffre(nirRpps);
      final avec = await masque('le dr Martin, rpps $dit');
      expect(avec.entities.any((e) => e.type == EntityType.rpps), isTrue);
      // Sans mot-clé, onze chiffres de Luhn valide ne suffisent pas (un faux
      // accord sur dix) : rien n'est converti.
      final sans = await masque('on compte $dit puis on s\'arrête');
      expect(sans.entities.where((e) => e.type == EntityType.rpps), isEmpty);
    });
  });

  group('téléphone dicté en « plus trente-trois » (P2-769)', () {
    // Plages réservées à la fiction (ARCEP), sans le zéro de tête.
    const plages = [
      '19900',
      '26191',
      '35301',
      '46571',
      '53649',
      '63998',
      '96191'
    ];
    // Les deux façons de dicter la suite : premier chiffre seul puis paires,
    // ou chiffre par chiffre.
    String dicte(String national, {bool paires = true, bool traits = true}) =>
        paires
            ? '${_unites[int.parse(national[0])]} '
                '${parPaires(national.substring(1), traits: traits)}'
            : chiffreParChiffre(national);

    test('corpus de 100 numéros (graine 42) : masqués en entier', () async {
      final alea = Random(42);
      for (var i = 0; i < 100; i++) {
        final national = plages[i % plages.length] +
            alea.nextInt(10000).toString().padLeft(4, '0');
        final plus = i % 5 == 0 ? 'Plus' : 'plus';
        final indicatif = i % 3 == 0 ? 'trente trois' : 'trente-trois';
        final dit = '$plus $indicatif '
            '${dicte(national, paires: i.isEven, traits: i % 3 != 0)}';
        final t = 'numéro de téléphone $dit, à rappeler';
        final r = await masque(t);
        expect(r.maskedText, 'numéro de téléphone [TELEPHONE_1], à rappeler',
            reason: 'cas $i');
        expect(t.substring(r.entities.single.start, r.entities.single.end), dit,
            reason: 'cas $i');
        expect(Ecluse.restore(r.maskedText, r.mapping), t, reason: 'cas $i');
      }
    });

    test('sans le mot « téléphone », rien de changé : non lu', () async {
      final r =
          await masque('appelez le plus trente-trois ${dicte('639981234')}');
      expect(r.entities.where((e) => e.type == EntityType.telephone), isEmpty);
    });

    test('« plus » ordinaire devant un nombre : jamais un téléphone', () async {
      for (final t in [
        'Le téléphone coûte plus trente-trois euros de frais.',
        'Au téléphone : deux plus trente-trois font trente-cinq.',
        'Par téléphone, il dit en vouloir plus, trente-trois, six, douze.',
        // « surplus » n'est pas « plus ».
        'téléphone en surplus trente-trois ${dicte('639981234')}',
      ]) {
        final r = await masque(t);
        expect(r.entities.where((e) => e.type == EntityType.telephone), isEmpty,
            reason: t);
      }
    });

    test('un numéro trop court ou trop long n\'est pas un téléphone', () async {
      for (final national in ['63998123', '6399812345']) {
        final r = await masque('téléphone plus trente-trois '
            '${chiffreParChiffre(national)} merci');
        expect(
            r.entities.where((e) => e.type == EntityType.telephone), isEmpty);
      }
    });

    test('un RPPS lu sur la suite reste masqué si « +33 » ne valide rien',
        () async {
      // Onze chiffres 330… à clé de Luhn valide : « +330… » n'est pas un
      // téléphone ; la lecture d'avant P2-769 doit rester.
      final n = rpps('3301234567');
      final dit = 'trente-trois ${chiffreParChiffre(n.substring(2))}';
      final r = await masque('praticien, rpps plus $dit');
      expect(r.maskedText, 'praticien, rpps plus [RPPS_1]');
    });
  });

  // Reprise de #1232 : la sonde a trouvé 106 phrases où le téléphone lu
  // prenait la place d'une donnée masquée sans lui.
  group('téléphone en « plus trente-trois » : rien de démasqué (P2-769)', () {
    const numero = 'trente-trois six trente-neuf quatre-vingt-dix-huit '
        'trente-trois quarante-cinq';

    // Donnée collée devant « Plus » ou « PLUS », et les mots qui ne doivent
    // jamais rester lisibles.
    const voisines = {
      'Mme Lambert': ['Lambert'],
      'madame Lambert': ['Lambert'],
      'Dr Lambert': ['Lambert'],
      'famille Mercier': ['Mercier'],
      'M. Mercier': ['Mercier'],
      'Monsieur Mercier': ['Mercier'],
      'Mme Lambert-Mercier': ['Lambert', 'Mercier'],
      'Mme d’Arcourt': ['Arcourt'],
      'Jeanne Lambert': ['Jeanne', 'Lambert'],
      '12 rue des Lilas': ['rue', 'Lilas'],
      '3 avenue Victor Hugo': ['avenue', 'Hugo'],
      '25000 Besançon': ['25000', 'Besançon'],
    };
    for (final plus in ['Plus', 'PLUS', 'plus']) {
      test('donnée devant « $plus » : masquée, et le numéro aussi', () async {
        for (final MapEntry(key: donnee, value: mots) in voisines.entries) {
          for (final lien in [' ', ' - ']) {
            final t = 'téléphone $donnee$lien$plus $numero merci';
            final r = await masque(t);
            for (final m in [...mots, 'six', 'neuf', 'quarante']) {
              expect(r.maskedText, isNot(contains(m)), reason: t);
            }
            expect(Ecluse.restore(r.maskedText, r.mapping), t);
          }
        }
      });
    }

    test('phrase en capitales : le nom qui avale « PLUS » reste masqué',
        () async {
      // Le numéro reste lu comme avant P2-769 : un nom peut mordre dessus.
      final r = await masque(
          'TÉLÉPHONE DE MME LAMBERT-MERCIER PLUS ${numero.toUpperCase()}');
      for (final m in ['LAMBERT', 'MERCIER']) {
        expect(r.maskedText, isNot(contains(m)));
      }
      // Sans nom entre les deux, le numéro est lu.
      final seul = await masque('TÉLÉPHONE : PLUS ${numero.toUpperCase()}');
      expect(seul.maskedText, 'TÉLÉPHONE : [TELEPHONE_1]');
    });

    test('nom ajouté par une règle plus tardive : toujours masqué', () async {
      // « Nguyen Plus » n'est lu comme un nom qu'après les nombres dictés.
      for (final t in [
        'téléphone patient Nguyen Plus $numero',
        'téléphone patient Diallo PLUS $numero merci',
        'téléphone Mme Lambert / Benali Plus $numero',
      ]) {
        final r = await masque(t);
        for (final m in ['Nguyen', 'Diallo', 'Lambert', 'Benali', 'quarante']) {
          expect(r.maskedText, isNot(contains(m)), reason: t);
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
      }
    });

    test('identifiant dicté après le numéro : masqué lui aussi', () async {
      final identifiants = [
        nir,
        rpps('1077588952'),
        // FINESS synthétique à clé de Luhn valide.
        '524328457',
      ];
      for (final lien in ['a', 'à', 'b', 'A']) {
        for (final id in identifiants) {
          final t = 'téléphone plus $numero $lien ${chiffreParChiffre(id)}';
          final r = await masque(t);
          expect(
              r.maskedText,
              'téléphone [TELEPHONE_1] $lien ${{
                15: '[NIR_1]',
                11: '[RPPS_1]',
                9: '[FINESS_1]'
              }[id.length]}');
          expect(Ecluse.restore(r.maskedText, r.mapping), t);
        }
      }
    });

    test('libellé d\'un autre identifiant juste avant : type inchangé',
        () async {
      // Onze chiffres 331… à clé de Luhn valide : aussi la forme d'un +33.
      final n = rpps('3312667708');
      final r = await masque('téléphone du cabinet, rpps plus trente-trois '
          '${chiffreParChiffre(n.substring(2))} merci');
      expect(r.maskedText, 'téléphone du cabinet, rpps plus [RPPS_1] merci');
    });
  });

  group('le mot « code » n\'annonce pas un identifiant (P2-273)', () {
    // Mesuré par P2-270 : avec « code » parmi les mots-clés de validation
    // faible, un code d'accès dicté chiffre par chiffre est pris pour un
    // FINESS ou un RPPS dès que sa clé tombe juste par hasard (un faux accord
    // sur dix). Phrases ordinaires **synthétiques**, sans identifiant.
    for (final t in [
      'Le code du coffre est cinq un six cinq un sept zéro deux six.',
      'Le code d\'accès de l\'alarme a changé, c\'est maintenant six quatre '
          'huit cinq neuf six huit neuf sept zéro un.',
      'Le code du digicode est quatre trois quatre cinq six cinq un sept '
          'trois zéro neuf.',
    ]) {
      test(t, () async {
        final r = await masque(t);
        expect(r.entities, isEmpty);
        expect(r.maskedText, t);
      });
    }
  });

  group('jamais sur un mot isolé ni sur une suite courte', () {
    test('« un », « six », « cent » dans une phrase', () async {
      for (final t in [
        'un patient est arrivé à six heures avec cent euros',
        'il a vu deux ou trois médecins, puis un infirmier',
        'cinq six sept huit neuf', // 5 mots : sous le seuil, sans mot-clé
      ]) {
        final r = await masque(t);
        expect(r.entities, isEmpty, reason: t);
        expect(r.maskedText, t);
      }
    });

    test('sans suite de mots-nombres, le résultat est celui d\'avant',
        () async {
      for (final t in [
        'Mme Camille Durand, née le 12/03/1984, habite 4 rue des Lilas.',
        'NIR $nir et RPPS $nirRpps, IBAN FR76 3000 6000 0112 3456 7890 189',
        'Tournez deux fois puis comptez dix.',
        '',
      ]) {
        final r = await masque(t);
        expect(r.warnings.where((w) => w.contains('dicté')), isEmpty,
            reason: t);
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
      }
    });

    test('les montants et dates en lettres ne sont pas des identifiants',
        () async {
      for (final t in [
        'le premier mars deux mille vingt-six, versement de deux cent '
            'cinquante mille euros',
        'comptez à voix haute : cinq, six, sept, huit, neuf, dix, onze, douze',
        'on a recensé huit cent quatre-vingt-dix-neuf mille neuf cents chaises',
      ]) {
        final r = await masque(t);
        expect(r.entities.where((e) => e.type != EntityType.nom), isEmpty,
            reason: t);
      }
    });
  });

  group('signalement d\'une suite dictée non reconnue', () {
    test('neuf mots-nombres ou plus qu\'aucune lecture ne valide', () async {
      const t = 'rappeler au un deux trois quatre cinq six sept huit neuf '
          'dix demain';
      final r = await masque(t);
      final w = r.warnings.where((m) => m.contains('nombre dicté non reconnu'));
      expect(w, hasLength(1));
      // Positions et compte, jamais de valeur du texte.
      expect(w.single, contains('position'));
      for (final mot in ['un', 'deux', 'trois', 'quatre', 'cinq']) {
        expect(w.single.contains(' $mot '), isFalse);
      }
      // Le texte n'est pas masqué ni modifié.
      expect(r.maskedText, t);
    });

    test('une suite reconnue ne déclenche pas le signalement', () async {
      final r = await masque('nir ${chiffreParChiffre(nir)}');
      expect(r.warnings.any((m) => m.contains('nombre dicté')), isFalse);
    });

    test('moins de neuf mots : pas de signalement', () async {
      final r = await masque('un deux trois quatre cinq six sept huit');
      expect(r.warnings.any((m) => m.contains('nombre dicté')), isFalse);
    });
  });

  group('coût', () {
    test('suite de mots-nombres : temps linéaire (400 000 caractères)',
        () async {
      await expectCroissanceLineaire((k) async {
        final t = 'deux trois quatre ' * k;
        await Ecluse.redact(t);
      }, n: 5600);
    });

    test('suite ambiguë (« quatre vingt dix sept ») : temps linéaire',
        () async {
      await expectCroissanceLineaire((k) async {
        final t = 'quatre vingt dix sept soixante quatre ' * k;
        await Ecluse.redact(t);
      }, n: 400);
    });
  });
}

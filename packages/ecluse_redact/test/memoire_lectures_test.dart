/// P2-1082 (spec P2-1067, fiche 2) : mémoire des lectures voisines, le temps
/// d'un appel à `redact`. Une clé incomplète changerait la sortie sans bruit :
/// ces tests fixent ce qui fait refuser une reprise, ce qu'une reprise rejoue,
/// et que rien ne survit à l'appel. Textes inventés.
library;

import 'dart:async';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/drapeaux.dart';
import 'package:test/test.dart';

class _Temoin {
  int appels = 0;
}

final _cle = Object();
final _cleTemoin = Object();

/// Textes qui passent par les deux lectures mémorisées : sigle porté comme
/// patronyme, particules en capitales, patronyme en capitales avant virgule.
const _textes = [
  'Mme Claire MAS a appelé le 06 39 98 12 34. M. Paul VAN DER BERG, né le '
      '12/03/1950, habite 12 rue des Lilas 25000 Besançon.',
  'DUVAL, Marc est arrivé au Service GÉRIATRIE. Dr Anne DE LA ROCHE le suit.\n'
      'Contact : anne.delaroche@exemple.fr — Mme Lucie MAS, 3 avenue de la\n'
      'Gare. Voir M. Hugo LE GOFF et Mme Claire MAS.',
];

List<Object> _image(RedactResult r) => [
      r.maskedText,
      for (final e in r.entities) [e.type, e.start, e.end, e.confidence],
    ];

T _lis<T extends Object>(String texte, T Function() calcul) =>
    memoire<T>('essai', texte, calcul, empreinte: (r) => '$r');

void main() {
  test('hors d\'un appel, rien n\'est gardé', () {
    var calculs = 0;
    int lire() => _lis('t', () => ++calculs);
    expect([lire(), lire()], [1, 2]);
  });

  test('reprise sous les mêmes réglages, recalcul sinon', () async {
    var calculs = 0;
    int lire([String texte = 't']) => _lis(texte, () {
          drapeau(_cle);
          return ++calculs;
        });
    await avecMemoire(() async {
      expect(lire(), 1);
      expect(lire(), 1);
      expect(lire('autre texte'), 2);
      // Un drapeau de zone lu pendant le calcul.
      runZoned(() => expect(lire(), 3), zoneValues: {_cle: true});
      // Un interrupteur statique, lu ou non.
      Interrupteurs.regleParticule = false;
      try {
        expect(lire(), 4);
      } finally {
        Interrupteurs.regleParticule = true;
      }
      expect(lire(), 1);
    });
  });

  test('une reprise rejoue les témoins et la coupure de titre', () async {
    void lire() => _lis('t', () {
          signale<_Temoin>(_cleTemoin, (t) => t.appels++);
          Interrupteurs.coupeTitreAppliquee = true;
          return 1;
        });
    await avecMemoire(() async {
      lire();
      final temoin = _Temoin();
      Interrupteurs.coupeTitreAppliquee = false;
      runZoned(lire, zoneValues: {_cleTemoin: temoin});
      expect(temoin.appels, 1);
      expect(Interrupteurs.coupeTitreAppliquee, isTrue);
    });
    Interrupteurs.coupeTitreAppliquee = false;
  });

  test('l\'englobante dépend de ce que lit une lecture imbriquée', () async {
    var calculs = 0;
    int dedans() => _lis('dedans', () {
          drapeau(_cle);
          signale<_Temoin>(_cleTemoin, (t) => t.appels++);
          return 1;
        });
    int dehors() => _lis('dehors', () {
          dedans();
          return ++calculs;
        });
    await avecMemoire(() async {
      dedans();
      expect(dehors(), 1); // `dedans` y est repris, non recalculé.
      runZoned(() => expect(dehors(), 2), zoneValues: {_cle: true});
      final temoin = _Temoin();
      runZoned(() => expect(dehors(), 1), zoneValues: {_cleTemoin: temoin});
      expect(temoin.appels, 1);
    });
  });

  test('depend : un résultat gardé par l\'appelant reste dans la clé',
      () async {
    var calculs = 0;
    final garde = <int>[7];
    await avecMemoire(() async {
      memoire<List<int>>('essai', 'dedans', () {
        drapeau(_cle);
        return garde;
      }, empreinte: (r) => '$r');
      int dehors() => _lis('dehors', () {
            depend(garde);
            return ++calculs;
          });
      expect(dehors(), 1);
      runZoned(() => expect(dehors(), 2), zoneValues: {_cle: true});
    });
  });

  test('mode vérification : aucune divergence, mêmes sorties', () async {
    final memoires = <Memoire>[];
    for (final texte in _textes) {
      final normale = await Ecluse.redact(texte);
      final verifiee = await observeMemoire(() {
        final m = Memoire(verifie: true);
        memoires.add(m);
        return m;
      }, () => Ecluse.redact(texte));
      expect(_image(verifiee), _image(normale));
    }
    expect(memoires.map((m) => m.divergences), everyElement(0));
    expect(memoires.fold(0, (n, m) => n + m.reprises), greaterThan(0),
        reason: 'sans reprise, le test ne vérifie rien');
  });

  test('rien ne passe d\'un appel à l\'autre, ni d\'un dossier à l\'autre',
      () async {
    final memoires = <Memoire>[];
    final entreesAuDepart = <int>[];
    final premier = Dossier();
    final second = Dossier();
    await observeMemoire(() {
      final m = Memoire();
      memoires.add(m);
      entreesAuDepart.add(m.entrees);
      return m;
    }, () async {
      await Ecluse.redact(_textes[0], dossier: premier);
      await Ecluse.redact(_textes[1], dossier: second);
      await Ecluse.redact(_textes[1], dossier: premier);
    });
    expect(memoires, hasLength(3));
    expect(memoires.toSet(), hasLength(3));
    expect(entreesAuDepart, everyElement(0));
    // Vidée dès la fin de l'appel : rien ne reste à lire après lui.
    expect(memoires.map((m) => m.entrees), everyElement(0));
    expect(memoires.map((m) => m.reprises), contains(greaterThan(0)));
  });

  // P2-1241 : quatre calculs refaits à l'identique par la seconde lecture.
  test('vue, cellules, patronymes et minuscules repris sans écart', () async {
    const textes = [
      'Nom;Prénom\nQuorvaux;Anne\nDrouvier;Paul\n',
      'mme quorvaux anne est passée.\nM. Paul DROUVIER, né le 12/03/1950, '
          'au 06 39 98 12\n34.\u200B Voir mme quorvaux anne.',
      'Mme Claire MAS a appelé. M. Paul VAN DER BERG, Née QUORVEL.',
    ];
    for (final t in textes) {
      final memoires = <Memoire>[];
      final sans = _image(await Ecluse.redact(t));
      final avec = await observeMemoire(() {
        final m = Memoire(verifie: true);
        memoires.add(m);
        return m;
      }, () => Ecluse.redact(t));
      expect(_image(avec), sans);
      expect(memoires.map((m) => m.divergences), everyElement(0));
      expect(memoires.fold(0, (n, m) => n + m.reprises), greaterThan(0));
      expect(memoires.map((m) => m.entrees), everyElement(0));
    }
  });
}

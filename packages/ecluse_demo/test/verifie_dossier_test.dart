import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:ecluse_demo/src/session_audit.dart';
import 'package:ecluse_demo/src/verifie_dossier.dart';
import 'package:test/test.dart';

/// P2-1230 (mesure P2-1215) : une commande vérifie un dossier de preuve
/// extrait. Chaque ligne « ACCEPTÉ » de la mesure est ici soit refusée, soit
/// montrée comme limite. Données synthétiques : des comptes par type.
const _canari = 'QUORVAUXCANARI';
const _lisezMoi = 'LISEZ-MOI.txt';
const _journal = 'journal-audit.jsonl';

/// Contenu d'une archive « stored » : en-têtes locaux lus à la suite.
Map<String, Uint8List> _lit(Uint8List zip) {
  final d = ByteData.sublistView(zip);
  final sortie = <String, Uint8List>{};
  var p = 0;
  while (d.getUint32(p, Endian.little) == 0x04034b50) {
    final taille = d.getUint32(p + 18, Endian.little);
    final lNom = d.getUint16(p + 26, Endian.little);
    final debut = p + 30 + lNom + d.getUint16(p + 28, Endian.little);
    sortie[utf8.decode(zip.sublist(p + 30, p + 30 + lNom))] =
        zip.sublist(debut, debut + taille);
    p = debut + taille;
  }
  return sortie;
}

Future<Map<String, List<int>>> _dossier(
    {int graine = 0, bool envois = true}) async {
  var t = DateTime.utc(2026, 12, 26, 3, graine);
  final s = SessionAudit(
      simulee: false, horloge: () => t = t.add(const Duration(minutes: 1)));
  if (envois) {
    const moteur = 'ecluse_redact 0.2.0 [nir,iban]';
    await s.journal
        .enregistrerMasquage(moteur: moteur, comptes: {'nom': 1 + graine});
    await s.journal.enregistrerRefusSecrets(moteur: moteur, nombre: 1);
    await s.journal
        .enregistrerMasquage(moteur: moteur, comptes: {'telephone': 3});
  }
  return _lit(s.dossierDePreuve());
}

List<String> _lignes(Map<String, List<int>> d) =>
    const LineSplitter().convert(utf8.decode(d[_journal]!));

Map<String, List<int>> _avecJournal(
        Map<String, List<int>> d, List<String> lignes) =>
    {...d, _journal: utf8.encode(lignes.map((l) => '$l\n').join())};

/// Faussaire : recalcule la chaîne (ce n'est pas une signature).
List<String> _rechaine(List<Map<String, Object?>> entrees) {
  var prev = auditGenesisHash;
  return [
    for (final (i, e) in entrees.indexed)
      () {
        final h = {...e}..remove('hash');
        h['seq'] = i;
        h['prev'] = prev;
        prev = hashEntryJson(h);
        return canonicalJson({...h, 'hash': prev});
      }()
  ];
}

/// Faussaire complet : il réécrit aussi le `LISEZ-MOI.txt`.
Map<String, List<int>> _reecritLisezMoi(Map<String, List<int>> d) {
  final lignes = _lignes(d);
  var texte = utf8.decode(d[_lisezMoi]!);
  texte = texte.replaceFirst(RegExp(r'[0-9a-f]{64}  journal-audit\.jsonl'),
      '${empreinteSha256(d[_journal]!)}  $_journal');
  texte = texte.replaceFirst(RegExp(r'Dernier hachage du journal : \w+\.'),
      'Dernier hachage du journal : ${(jsonDecode(lignes.last) as Map)['hash']}.');
  texte = texte.replaceFirst(
      RegExp(r'de cette session : \d+'), 'de cette session : ${lignes.length}');
  return {...d, _lisezMoi: utf8.encode(texte)};
}

void main() {
  late Map<String, List<int>> d;
  setUp(() async => d = await _dossier());

  void refuse(Map<String, List<int>> altere, String motif) {
    final r = verifieDossier(altere);
    expect(r.refus, contains(motif));
    expect(r.refus, isNot(contains(_canari)));
  }

  test('dossier tel quel, et dossier vide : acceptés', () async {
    expect(verifieDossier(d).refus, isNull);
    expect(verifieDossier(d).entrees, 3);
    final vide = verifieDossier(await _dossier(envois: false));
    expect(vide.refus, isNull);
    expect(vide.entrees, 0);
  });

  test('LISEZ-MOI réenregistré en fins de ligne Windows : accepté', () {
    final crlf = utf8.decode(d[_lisezMoi]!).replaceAll('\n', '\r\n');
    expect(verifieDossier({...d, _lisezMoi: utf8.encode(crlf)}).refus, isNull);
  });

  test('une pièce absente est refusée', () {
    for (final nom in d.keys) {
      refuse({...d}..remove(nom), 'pièce absente : $nom');
    }
  });

  group('lignes « ACCEPTÉ » de P2-1215 : refusées', () {
    test('dernier saut de ligne devenu une espace', () {
      final octets = [...d[_journal]!]..last = 0x20;
      refuse({...d, _journal: octets}, 'dernier saut de ligne');
    });

    test('clé « reason » nulle retirée', () {
      final l = _lignes(d)
        ..[0] = _lignes(d)[0].replaceFirst('"reason":null,', '');
      refuse(_avecJournal(d, l), 'ligne 1 : forme non canonique');
    });

    test('clé en double, fausse valeur devant', () {
      final l = _lignes(d);
      l[1] = '{"op":"$_canari",${l[1].substring(1)}';
      refuse(_avecJournal(d, l), 'ligne 2 : forme non canonique');
    });

    test('coupe entre deux entrées', () {
      refuse(_avecJournal(d, _lignes(d)..removeLast()), 'nombre d\'entrées');
    });

    test('compte modifié puis rechaîné', () {
      final e = [
        for (final l in _lignes(d)) jsonDecode(l) as Map<String, Object?>
      ];
      e[0]['counts'] = {'nom': 999};
      refuse(_avecJournal(d, _rechaine(e)), 'dernier hachage');
    });

    test('journal entier d\'une autre session', () async {
      final b = await _dossier(graine: 1);
      refuse({...d, _journal: b[_journal]!}, 'dernier hachage');
    });

    test('page d\'une autre session', () async {
      final b = await _dossier(graine: 1);
      const page = 'rapport-dpo.html';
      refuse({...d, page: b[page]!}, 'empreinte de $page');
    });
  });

  group('refus sans rien recopier', () {
    test('journal illisible, clé inconnue, chaîne rompue', () {
      refuse(_avecJournal(d, [_canari]), 'ligne 1 : illisible');
      final l = _lignes(d);
      refuse(_avecJournal(d, ['{"$_canari":1}']), 'ligne 1 : illisible');
      refuse(
          _avecJournal(
              d, [l[0].replaceFirst('"nom":1', '"nom":2'), l[1], l[2]]),
          'chaîne rompue');
      refuse({
        ...d,
        _journal: [0xff, 0x0a]
      }, 'UTF-8');
    });

    test('horodatage libre puis rechaîné', () {
      final e = [
        for (final l in _lignes(d)) jsonDecode(l) as Map<String, Object?>
      ];
      e[0]['ts'] = _canari;
      refuse(_avecJournal(d, _rechaine(e)), 'horodatage');
    });

    test('LISEZ-MOI sans empreinte, ou avec une ligne en double', () {
      final texte = utf8.decode(d[_lisezMoi]!);
      final sans = texte.replaceFirst(RegExp(r'[0-9a-f]{64}  journal.*\n'), '');
      refuse({...d, _lisezMoi: utf8.encode(sans)}, 'LISEZ-MOI.txt');
      final double_ = '$texte\nDernier hachage du journal : aucun.\n';
      refuse({...d, _lisezMoi: utf8.encode(double_)}, 'LISEZ-MOI.txt');
    });
  });

  group('limites : acceptées, et dites par la commande', () {
    test('journal coupé ET LISEZ-MOI réécrit', () {
      final coupe = _avecJournal(d, _lignes(d)..removeLast());
      expect(verifieDossier(_reecritLisezMoi(coupe)).refus, isNull);
    });

    test('compte modifié, rechaîné ET LISEZ-MOI réécrit', () {
      final e = [
        for (final l in _lignes(d)) jsonDecode(l) as Map<String, Object?>
      ];
      e[0]['counts'] = {'nom': 999};
      final faux = _reecritLisezMoi(_avecJournal(d, _rechaine(e)));
      expect(verifieDossier(faux).refus, isNull);
    });
  });

  group('commande', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync(_canari));
    tearDown(() => dir.deleteSync(recursive: true));

    (int, String) lance(List<String> args) {
      final sortie = StringBuffer();
      final code = commandeVerifieDossier(args, sortie: sortie);
      return (code, '$sortie');
    }

    void ecrit(Map<String, List<int>> pieces) {
      for (final p in pieces.entries) {
        File('${dir.path}/${p.key}').writeAsBytesSync(p.value);
      }
    }

    test('0 si cohérent, avec les limites écrites', () {
      ecrit(d);
      final (code, texte) = lance([dir.path]);
      expect(code, 0);
      expect(texte, contains('3 entrées'));
      expect(texte, contains('n\'est pas une signature'));
      expect(texte, contains('raccourci'));
      expect(texte, isNot(contains(_canari)));
    });

    test('1 si refusé, sans chemin ni contenu', () {
      ecrit({...d}..remove(_journal));
      final (code, texte) = lance([dir.path]);
      expect(code, 1);
      expect(texte, contains('REFUSÉ'));
      expect(texte, isNot(contains(_canari)));
    });

    test('1 pour une pièce trop grosse, sans la lire', () {
      ecrit(d);
      File('${dir.path}/$_journal').openSync(mode: FileMode.write)
        ..truncateSync(33 * 1024 * 1024)
        ..closeSync();
      final (code, texte) = lance([dir.path]);
      expect(code, 1);
      expect(texte, contains('trop grosse : $_journal'));
    });

    test('64 sans dossier ou avec un chemin qui n\'en est pas un', () {
      expect(lance([]).$1, 64);
      final (code, texte) = lance(['${dir.path}/$_canari']);
      expect(code, 64);
      expect(texte, isNot(contains(_canari)));
    });
  });
}

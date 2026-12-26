import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/motif_refus.dart';
import 'package:ecluse_ingest/src/parties_archive.dart';
import 'package:ecluse_ingest/src/xlsx_xml.dart';
import 'package:ecluse_ingest/src/zip_guard.dart';
import 'package:test/test.dart';

/// Budget commun aux parties d'une archive (P2-1185, `agent/specs/P2-982.md`).
/// Contenu entièrement inventé.
const String _espace = 'urn:essai';

/// Une partie de quatre balises.
const String _partie = '<r xmlns="$_espace"><a>x</a></r>';

PartiesArchive _parties(List<String> noms,
    {int octets = 1 << 20, int balises = 1000}) {
  final archive = Archive();
  for (final nom in noms) {
    final contenu = utf8.encode(_partie);
    archive.addFile(ArchiveFile(nom, contenu.length, contenu));
  }
  // Passée par un vrai ZIP : la lecture bornée part des octets compressés.
  return PartiesArchive(ZipDecoder().decodeBytes(ZipEncoder().encode(archive)),
      octets: octets,
      balises: balises,
      format: '.pptx',
      contenant: 'la présentation',
      etape: 'partie de la présentation',
      neutre: RegExp(r'^neutre\.xml$'),
      absente: () => throw const RefusTableur(IngestRefused('partie absente')));
}

void main() {
  const noms = ['a.xml', 'b.xml', 'c.xml'];

  test('les octets se comptent sur toutes les parties ensemble', () {
    final taille = utf8.encode(_partie).length;
    final parties = _parties(noms, octets: taille * 2);
    parties.xml('a.xml', 'r', _espace);
    parties.xml('b.xml', 'r', _espace);
    expect(() => parties.xml('c.xml', 'r', _espace),
        throwsA(isA<ZipBombDetected>()));
  });

  test('les balises aussi, avec un motif qui nomme le format', () {
    final parties = _parties(noms, balises: 8);
    parties.xml('a.xml', 'r', _espace);
    parties.xml('b.xml', 'r', _espace);
    expect(
        () => parties.xml('c.xml', 'r', _espace),
        throwsA(isA<RefusTableur>()
            .having((e) => e.refus.code, 'code', refusArchiveTropDense)
            .having((e) => e.refus.reason, 'motif',
                contains('.pptx refusé : la présentation'))));
  });

  test('partie absente ou relue : refus du lecteur', () {
    final parties = _parties(noms);
    parties.xml('a.xml', 'r', _espace);
    for (final nom in ['a.xml', 'z.xml']) {
      expect(() => parties.xml(nom, 'r', _espace), throwsA(isA<RefusTableur>()),
          reason: nom);
    }
  });

  test('toute partie non lue et non neutre est signalée', () {
    final parties = _parties(['a.xml', 'b.xml', 'neutre.xml']);
    parties.xml('a.xml', 'r', _espace);
    expect(parties.resteNonLu, isTrue);
    parties.xml('b.xml', 'r', _espace);
    expect(parties.resteNonLu, isFalse);
  });
}

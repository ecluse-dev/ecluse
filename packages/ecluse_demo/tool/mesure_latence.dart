// Mesure P2-758 : latence de bout en bout de la démo selon la taille et le
// format du document. Ne corrige rien.
//
// Chemins mesurés (chacun nommé dans la colonne « chemin » de la sortie) :
//  - `http` : le vrai gestionnaire de la démo (`buildHandler`) servi sur
//    `127.0.0.1`, port libre, interrogé par `HttpClient` ; durée de l'aller
//    retour complet, corps lu. Réponse du LLM : `ClientSimule` (mode
//    répétition), aucun réseau hors boucle locale. Étapes : `depot`
//    (`POST /api/ingest`), `apercu` (`POST /api/apercu`), `envoi_apercu`
//    (`POST /api/process` avec `apercuId`, tout accepté : masquage + consigne
//    + LLM simulé + restauration), `envoi_direct` (`POST /api/process` sans
//    aperçu : même travail, sans l'étape aperçu).
//  - `moteur` : les mêmes appels de bibliothèque que `RedactService.process`
//    (`Ecluse.redact` du texte, `Ecluse.redact` de la consigne,
//    `ClientSimule.complete`, `Dossier.restoreAvecRapport`), chronométrés un à
//    un dans le processus. Le trajet HTTP ne permet pas de séparer
//    l'envoi simulé de la restauration ; ce chemin le fait. Ce n'est pas la
//    démo entière : c'est son découpage.
//
// Texte d'entrée : celui que rend `POST /api/ingest` (donc ce que la page
// mettrait dans la zone de texte), le même pour les étapes suivantes.
//
// Sortie : TSV, jamais un texte ni une valeur : fichier, nombre de
// caractères, entités, étape, chemin, médiane (ms), pire cas (ms), les passes.
//
// Usage (depuis packages/ecluse_demo ; documents : bench/generate_documents_latence.py) :
//   dart run tool/mesure_latence.dart DOSSIER_DOCUMENTS [PASSES]
import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random;

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

const _instruction = 'Résume ce document.';
const _graine = 42;

Future<void> main(List<String> args) async {
  if (args.isEmpty || args.length > 2) {
    stderr.writeln('usage : mesure_latence DOSSIER_DOCUMENTS [PASSES]');
    exitCode = 64;
    return;
  }
  final passes = args.length > 1 ? int.parse(args[1]) : 5;
  final fichiers = Directory(args[0])
      .listSync()
      .whereType<File>()
      .where((f) => RegExp(r'\.(txt|docx|pdf)$').hasMatch(f.path))
      .toList()
    ..sort((a, b) => _cle(a.path).compareTo(_cle(b.path)));

  final ref =
      EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
  await ref.preload();
  await ref.rareDiseases.load();
  await ref.firstNameFrequencies.load();
  final prenoms = PrenomsInsee(ref.firstNameFrequencies);

  final service = RedactService(const ClientSimule(),
      reference: ref,
      audit: SessionAudit(simulee: true),
      numerotationDecalee: Random(_graine));
  // Mêmes formats que la démo (`bin/serve.dart`) : sans cette ligne, Word est
  // refusé par défaut (P2-780) et les `.docx` ne seraient plus mesurés.
  final handler = buildHandler(
      redactService: service,
      webDirectory: Directory('web'),
      formats: {
        ...formatsParDefaut,
        ...formatsBureautiques,
        ...formatsTableurs,
      });
  final serveur =
      await shelf_io.serve(handler, InternetAddress.loopbackIPv4, 0);
  final http = HttpClient();
  Future<(Map<String, dynamic>, int)> poste(
      String chemin, Map<String, Object?> corps) async {
    final chrono = Stopwatch()..start();
    final req = await http
        .postUrl(Uri.parse('http://127.0.0.1:${serveur.port}/$chemin'));
    req.headers.contentType =
        ContentType('application', 'json', charset: 'utf-8');
    req.add(utf8.encode(jsonEncode(corps)));
    final rep = await req.close();
    final octets = await rep.fold<List<int>>([], (a, b) => a..addAll(b));
    chrono.stop();
    final json = jsonDecode(utf8.decode(octets)) as Map<String, dynamic>;
    return (json, chrono.elapsedMicroseconds);
  }

  stdout.writeln('fichier\tcaracteres\tentites\tetape\tchemin\tmediane_ms\t'
      'pire_ms\tpasses_ms');
  for (final f in fichiers) {
    final nom = f.uri.pathSegments.last;
    final octets = f.readAsBytesSync();
    final t = <String, List<int>>{
      'depot': [],
      'apercu': [],
      'envoi_apercu': [],
      'envoi_direct': [],
      'masquage_texte': [],
      'masquage_consigne': [],
      'llm_simule': [],
      'restauration': [],
    };
    var caracteres = 0;
    var entites = 0;
    String? refus;
    String? motif;
    for (var k = 0; k < passes && refus == null; k++) {
      final (dep, us0) = await poste(
          'api/ingest', {'filename': nom, 'bytes': base64Encode(octets)});
      if (dep['error'] != null) {
        refus = 'refus_depot';
        motif = dep['error'] as String;
        break;
      }
      final texte = dep['text'] as String;
      caracteres = texte.length;
      t['depot']!.add(us0);

      final (ap, us1) = await poste(
          'api/apercu', {'text': texte, 'instruction': _instruction});
      if (ap['error'] != null) {
        refus = 'refus_apercu';
        motif = ap['error'] as String;
        break;
      }
      t['apercu']!.add(us1);
      final (env, us2) = await poste('api/process', {
        'text': texte,
        'instruction': _instruction,
        'apercuId': ap['apercuId'],
        'refusees': <int>[],
      });
      if (env['error'] != null) {
        refus = 'refus_envoi_apercu';
        motif = env['error'] as String;
        break;
      }
      t['envoi_apercu']!.add(us2);
      entites = (env['entities'] as List).length;

      final (dir, us3) = await poste(
          'api/process', {'text': texte, 'instruction': _instruction});
      if (dir['error'] != null) {
        refus = 'refus_envoi_direct';
        motif = dir['error'] as String;
        break;
      }
      t['envoi_direct']!.add(us3);

      // Découpage dans le processus, mêmes appels que RedactService.process.
      final dossier = Dossier(
          regle: RegleNoms.inclusion, numerotationDecalee: Random(_graine));
      try {
        var c = Stopwatch()..start();
        final r = await Ecluse.redact(texte,
            dossier: dossier,
            riskReference: ref,
            maladiesRares: ref.rareDiseases,
            prenomsInsee: prenoms);
        t['masquage_texte']!.add((c..stop()).elapsedMicroseconds);
        c = Stopwatch()..start();
        final cons = await Ecluse.redact(_instruction,
            dossier: dossier,
            maladiesRares: ref.rareDiseases,
            prenomsInsee: prenoms);
        t['masquage_consigne']!.add((c..stop()).elapsedMicroseconds);
        c = Stopwatch()..start();
        final rep = await const ClientSimule()
            .complete(r.maskedText, instruction: cons.maskedText);
        t['llm_simule']!.add((c..stop()).elapsedMicroseconds);
        c = Stopwatch()..start();
        dossier.restoreAvecRapport(rep);
        t['restauration']!.add((c..stop()).elapsedMicroseconds);
      } finally {
        dossier.fermer();
      }
    }
    if (refus != null) {
      // Un document refusé n'est plus un trou silencieux dans le tableau : le
      // motif (message fixe de la démo, jamais une valeur du document) va sur
      // la sortie d'erreur et le code de sortie est non nul.
      stdout.writeln('$nom\t-\t-\t$refus\thttp\t-\t-\t-');
      stderr.writeln('REFUS $nom ($refus) : $motif');
      exitCode = 1;
      continue;
    }
    t.forEach((etape, us) {
      final tri = [...us]..sort();
      final med = tri[tri.length ~/ 2] / 1000;
      final pire = tri.last / 1000;
      final chemin = etape.startsWith('masquage') ||
              etape == 'llm_simule' ||
              etape == 'restauration'
          ? 'moteur'
          : 'http';
      stdout.writeln('$nom\t$caracteres\t$entites\t$etape\t$chemin\t'
          '${med.toStringAsFixed(1)}\t${pire.toStringAsFixed(1)}\t'
          '${us.map((u) => (u / 1000).toStringAsFixed(1)).join(',')}');
    });
  }
  http.close(force: true);
  await serveur.close(force: true);
  stdout.writeln(
      '# maxRss Mo\t${(ProcessInfo.maxRss / 1048576).toStringAsFixed(0)}');
}

/// Ordre : nombre de pages croissant, puis txt, docx, pdf.
String _cle(String chemin) {
  final nom = chemin.split('/').last;
  final m = RegExp(r'^(\d+)p\.(\w+)$').firstMatch(nom);
  if (m == null) return nom;
  final fmt = {'txt': 0, 'docx': 1, 'pdf': 2}[m.group(2)] ?? 9;
  return '${m.group(1)!.padLeft(5, '0')}$fmt';
}

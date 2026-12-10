// Sonde de mesure P2-499 (décision 96) : recherche de boucles sans fin,
// d'arrêts mémoire et de lectures de plus de 2 s dans l'ingestion PDF.
//
// Aucune correction : ce script construit des PDF synthétiques (aucun
// document réel, texte inventé), les passe un par un à `ingestPdf` dans un
// processus séparé, et relève le motif, la durée et la mémoire de pointe.
// Un processus par cas : un PDF qui boucle ou qui épuise la mémoire est tué
// sans emporter la mesure des autres, et la mémoire de pointe de chaque cas
// est la sienne.
//
// Pourquoi un script et pas un test : un cas qui boucle sans fin ferait
// bloquer la CI ; la fiche demande des témoins reproductibles (fichier
// généré, graine), pas des tests rouges (type `mesure`).
//
// Usage, depuis `packages/ecluse_ingest` :
//   dart run tool/sonde_p2_499.dart liste
//   dart run tool/sonde_p2_499.dart tout [délai_s] [mémoire_Mo]
//   dart run tool/sonde_p2_499.dart ecrire <dossier>
//   dart run tool/sonde_p2_499.dart cas <nom>
//
// Graine fixe (499) pour la famille tirée au hasard ; toutes les autres
// familles sont énumérées.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';

const int graine = 499;

/// Texte affiché par chaque témoin : inventé, pour vérifier qu'un PDF lu
/// rend bien son texte.
const String marqueur = 'Patient ZORGLUB Norbert';

/// Constructeur de PDF : objets numérotés dans l'ordre d'ajout.
final class Pdf {
  final List<String> _dicts = [];
  final List<List<int>?> _streams = [];

  int add(String dict, [List<int>? stream]) {
    _dicts.add(dict);
    _streams.add(stream);
    return _dicts.length;
  }

  void set(int n, String dict, [List<int>? stream]) {
    _dicts[n - 1] = dict;
    _streams[n - 1] = stream;
  }

  /// Flux de contenu, en clair ou compressé (Flate).
  int content(String ops, {String extra = '', bool flate = false}) {
    final raw = latin1.encode(ops);
    final data = flate ? zlib.encode(raw) : raw;
    final filter = flate ? ' /Filter /FlateDecode' : '';
    return add('<< /Length ${data.length}$filter$extra >>', data);
  }

  Uint8List bytes() {
    final out = BytesBuilder();
    final offsets = <int>[];
    out.add(latin1.encode('%PDF-1.7\n%\xe2\xe3\xcf\xd3\n'));
    for (var i = 0; i < _dicts.length; i++) {
      offsets.add(out.length);
      out.add(latin1.encode('${i + 1} 0 obj\n${_dicts[i]}'));
      final s = _streams[i];
      if (s != null) {
        out.add(latin1.encode('\nstream\n'));
        out.add(s);
        out.add(latin1.encode('\nendstream'));
      }
      out.add(latin1.encode('\nendobj\n'));
    }
    final xref = out.length;
    final sb = StringBuffer('xref\n0 ${_dicts.length + 1}\n'
        '0000000000 65535 f \n');
    for (final o in offsets) {
      sb.write('${o.toString().padLeft(10, '0')} 00000 n \n');
    }
    sb.write('trailer\n<< /Size ${_dicts.length + 1} /Root 1 0 R >>\n'
        'startxref\n$xref\n%%EOF\n');
    out.add(latin1.encode(sb.toString()));
    return out.takeBytes();
  }
}

/// Paramètres du piège de P2-459 (cas P1 de la sonde sur #803) : prédicteur
/// TIFF à ligne vide, sur lequel le prédicteur de `pdf_cos` boucle sans fin.
const String piege =
    '/Filter /FlateDecode /DecodeParms << /Predictor 2 /Colors 0 >>';

/// Flux piégé (64 octets compressés), avec [extra] dans son dictionnaire.
int fluxPiege(Pdf p, [String extra = '']) {
  final data = zlib.encode(List<int>.filled(64, 7));
  return p.add('<< /Length ${data.length} $piege $extra >>', data);
}

/// Squelette : catalogue (1), arbre des pages (2), page (3), contenu (4),
/// police Helvetica (5). [ressources] et [ops] complètent la page.
({Pdf pdf, int page}) squelette() {
  final p = Pdf();
  p.add('<< /Type /Catalog /Pages 2 0 R >>');
  p.add('<< /Type /Pages /Kids [3 0 R] /Count 1 >>');
  p.add(''); // page, posée par [finir]
  p.add(''); // contenu, posé par [finir]
  p.add('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding >>');
  return (pdf: p, page: 3);
}

Uint8List finir(Pdf p, String ressources, String ops) {
  // Polices du conteneur réunies à /F1 : un dictionnaire n'a qu'une clé
  // /Font.
  var polices = '';
  final m = RegExp(r'^/Font << (.*?) >>').firstMatch(ressources);
  if (m != null) {
    polices = ' ${m.group(1)!}';
    ressources = ressources.substring(m.end);
  }
  final texte = 'BT /F1 12 Tf 72 720 Td ($marqueur) Tj ET\n';
  final data = latin1.encode('$texte$ops\n');
  p.set(4, '<< /Length ${data.length} >>', data);
  p.set(
      3,
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] '
      '/Resources << /Font << /F1 5 0 R$polices >> $ressources >> /Contents 4 0 R >>');
  return p.bytes();
}

/// Un piège : entrées de ressources et opérateurs qui le déclenchent.
typedef Piege = ({String ressources, String ops});

/// Pièges hors de la mesure de `main` : flux que la bibliothèque décode en
/// interprétant la page, sans qu'aucun ne soit un contenu, un formulaire
/// dessiné, un motif de pavage, une procédure de glyphe ou un flux de police.
final Map<String, Piege Function(Pdf)> pieges = {
  'icc': (p) {
    final icc = fluxPiege(p, '/N 3');
    return (
      ressources: '/ColorSpace << /C0 [/ICCBased $icc 0 R] >>',
      ops: '/C0 cs 0.1 0.2 0.3 sc 0 0 10 10 re f',
    );
  },
  'icc_trait': (p) {
    final icc = fluxPiege(p, '/N 3');
    return (
      ressources: '/ColorSpace << /C0 [/ICCBased $icc 0 R] >>',
      ops: '/C0 CS 0.1 0.2 0.3 SC 0 0 m 10 10 l S',
    );
  },
  'separation': (p) {
    final f =
        fluxPiege(p, '/FunctionType 4 /Domain [0 1] /Range [0 1 0 1 0 1]');
    return (
      ressources:
          '/ColorSpace << /C0 [/Separation /Encre /DeviceRGB $f 0 R] >>',
      ops: '/C0 cs 0.5 sc 0 0 10 10 re f',
    );
  },
  'degrade_fonction4': (p) {
    final f =
        fluxPiege(p, '/FunctionType 4 /Domain [0 1] /Range [0 1 0 1 0 1]');
    return (
      ressources: '/Shading << /S0 << /ShadingType 2 /ColorSpace /DeviceRGB '
          '/Coords [0 0 100 0] /Function $f 0 R >> >>',
      ops: 'q 0 0 100 100 re W n /S0 sh Q',
    );
  },
  'degrade_fonction0': (p) {
    final f = fluxPiege(
        p,
        '/FunctionType 0 /Domain [0 1] /Range [0 1 0 1 0 1] /Size [2] '
        '/BitsPerSample 8');
    return (
      ressources: '/Shading << /S0 << /ShadingType 2 /ColorSpace /DeviceRGB '
          '/Coords [0 0 100 0] /Function $f 0 R >> >>',
      ops: 'q 0 0 100 100 re W n /S0 sh Q',
    );
  },
  'degrade_maillage': (p) {
    final s = fluxPiege(
        p,
        '/ShadingType 4 /ColorSpace /DeviceRGB /BitsPerCoordinate 8 '
        '/BitsPerComponent 8 /BitsPerFlag 8 /Decode [0 100 0 100 0 1 0 1 0 1]');
    return (
      ressources: '/Shading << /S0 $s 0 R >>',
      ops: 'q 0 0 100 100 re W n /S0 sh Q',
    );
  },
  'motif_degrade': (p) {
    final f =
        fluxPiege(p, '/FunctionType 4 /Domain [0 1] /Range [0 1 0 1 0 1]');
    return (
      ressources: '/Pattern << /P0 << /PatternType 2 /Shading << '
          '/ShadingType 2 /ColorSpace /DeviceRGB /Coords [0 0 100 0] '
          '/Function $f 0 R >> >> >>',
      ops: '/Pattern cs /P0 scn 0 0 100 100 re f',
    );
  },
  'masque_souple': (p) {
    final g = fluxPiege(
        p,
        '/Type /XObject /Subtype /Form /BBox [0 0 100 100] '
        '/Group << /S /Transparency /CS /DeviceGray >>');
    return (
      ressources: '/ExtGState << /G0 << /SMask << /S /Luminosity '
          '/G $g 0 R >> >> >>',
      ops: 'q /G0 gs 0 0 10 10 re f Q',
    );
  },
  'masque_souple_police': (p) {
    final tu = fluxPiege(p);
    final font = p.add('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
        '/ToUnicode $tu 0 R >>');
    final ops = 'BT /E 1 Tf 0 0 Td (x) Tj ET';
    final c = latin1.encode(ops);
    final g = p.add(
        '<< /Length ${c.length} /Type /XObject /Subtype /Form '
        '/BBox [0 0 100 100] /Group << /S /Transparency /CS /DeviceGray >> '
        '/Resources << /Font << /E $font 0 R >> >> >>',
        c);
    return (
      ressources: '/ExtGState << /G0 << /SMask << /S /Luminosity '
          '/G $g 0 R >> >> >>',
      ops: 'q /G0 gs 0 0 10 10 re f Q',
    );
  },
  'police_par_gs': (p) {
    final tu = fluxPiege(p);
    final font = p.add('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
        '/ToUnicode $tu 0 R >>');
    return (
      ressources: '/ExtGState << /G0 << /Font [$font 0 R 12] >> >>',
      ops: 'BT /G0 gs 72 600 Td (x) Tj ET',
    );
  },
  'image': (p) {
    final im = fluxPiege(
        p,
        '/Type /XObject /Subtype /Image /Width 8 /Height 8 '
        '/ColorSpace /DeviceGray /BitsPerComponent 8');
    return (
      ressources: '/XObject << /I0 $im 0 R >>',
      ops: 'q 10 0 0 10 0 0 cm /I0 Do Q',
    );
  },
  'image_masque': (p) {
    final sm = fluxPiege(
        p,
        '/Type /XObject /Subtype /Image /Width 8 /Height 8 '
        '/ColorSpace /DeviceGray /BitsPerComponent 8');
    final data = List<int>.filled(64, 9);
    final im = p.add(
        '<< /Length 64 /Type /XObject /Subtype /Image /Width 8 /Height 8 '
        '/ColorSpace /DeviceGray /BitsPerComponent 8 /SMask $sm 0 R >>',
        data);
    return (
      ressources: '/XObject << /I0 $im 0 R >>',
      ops: 'q 10 0 0 10 0 0 cm /I0 Do Q',
    );
  },
  'image_en_ligne': (p) {
    final z = latin1.decode(zlib.encode(List<int>.filled(64, 7)));
    return (
      ressources: '',
      ops: 'q 10 0 0 10 0 0 cm BI /W 8 /H 8 /BPC 8 /CS /G /F /Fl '
          '/DP << /Predictor 2 /Colors 0 >> ID $z EI Q',
    );
  },
  'transfert': (p) {
    final f = fluxPiege(p, '/FunctionType 4 /Domain [0 1] /Range [0 1]');
    return (
      ressources: '/ExtGState << /G0 << /TR $f 0 R >> >>',
      ops: 'q /G0 gs 0 0 10 10 re f Q',
    );
  },
  'trame': (p) {
    final f = fluxPiege(p, '/HalftoneType 6 /Width 8 /Height 8');
    return (
      ressources: '/ExtGState << /G0 << /HT $f 0 R >> >>',
      ops: 'q /G0 gs 0 0 10 10 re f Q',
    );
  },
};

/// Conteneurs : où le piège est posé. Chacun rend (ressources, ops) de la
/// page.
final Map<String, Piege Function(Pdf, Piege)> conteneurs = {
  'page': (p, x) => x,
  'formulaire': (p, x) {
    final c = latin1.encode(x.ops);
    final f = p.add(
        '<< /Length ${c.length} /Type /XObject /Subtype /Form '
        '/BBox [0 0 612 792] /Resources << ${x.ressources} >> >>',
        c);
    return (ressources: '/XObject << /X0 $f 0 R >>', ops: '/X0 Do');
  },
  'glyphe_type3': (p, x) {
    final c = latin1.encode('0 0 d0 ${x.ops}');
    final g = p.add('<< /Length ${c.length} >>', c);
    final t3 = p.add('<< /Type /Font /Subtype /Type3 '
        '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
        '/CharProcs << /a $g 0 R >> /Encoding << /Type /Encoding '
        '/Differences [97 /a] >> /FirstChar 97 /LastChar 97 '
        '/Widths [1000] /Resources << ${x.ressources} >> >>');
    return (
      ressources: '/Font << /T3 $t3 0 R >>',
      ops: 'BT /T3 12 Tf 72 600 Td (a) Tj ET',
    );
  },
  'motif_pavage': (p, x) {
    final c = latin1.encode(x.ops);
    final m = p.add(
        '<< /Length ${c.length} /PatternType 1 /PaintType 1 /TilingType 1 '
        '/BBox [0 0 100 100] /XStep 100 /YStep 100 '
        '/Resources << ${x.ressources} >> >>',
        c);
    return (
      ressources: '/Pattern << /M0 $m 0 R >>',
      ops: '/Pattern cs /M0 scn 0 0 200 200 re f',
    );
  },
};

/// Cas de coût : formulaires en éventail, F^k où chacun dessine m fois le
/// suivant (m^k exécutions du dernier), le dernier affiche du texte.
Uint8List eventailFormulaires(int k, int m) {
  final s = squelette();
  final p = s.pdf;
  var suivant = p.content('BT /F1 1 Tf (x) Tj ET');
  // Le dernier formulaire hérite de /F1 par ses propres ressources.
  p.set(
      suivant,
      '<< /Length 20 /Type /XObject /Subtype /Form '
      '/BBox [0 0 10 10] /Resources << /Font << /F1 5 0 R >> >> >>',
      latin1.encode('BT /F1 1 Tf (x) Tj ET'));
  for (var i = 1; i < k; i++) {
    final ops = List.filled(m, '/X Do').join(' ');
    final c = latin1.encode(ops);
    suivant = p.add(
        '<< /Length ${c.length} /Type /XObject /Subtype /Form '
        '/BBox [0 0 10 10] /Resources << /XObject << /X $suivant 0 R >> >> >>',
        c);
  }
  final ops = List.filled(m, '/X Do').join(' ');
  return finir(p, '/XObject << /X $suivant 0 R >>', ops);
}

/// Cas de coût : polices Type3 en éventail, T^k où chaque glyphe affiche m
/// fois le glyphe de la police suivante.
Uint8List eventailType3(int k, int m) {
  final s = squelette();
  final p = s.pdf;
  int type3(String glyphe, String ressources) {
    final c = latin1.encode('0 0 d0 $glyphe');
    final g = p.add('<< /Length ${c.length} >>', c);
    return p.add('<< /Type /Font /Subtype /Type3 '
        '/FontBBox [0 0 1000 1000] /FontMatrix [0.001 0 0 0.001 0 0] '
        '/CharProcs << /a $g 0 R >> /Encoding << /Type /Encoding '
        '/Differences [97 /a] >> /FirstChar 97 /LastChar 97 '
        '/Widths [1000] /Resources << $ressources >> >>');
  }

  var suivant = type3('0 0 1 1 re f', '');
  final chaine = 'a' * m;
  for (var i = 1; i < k; i++) {
    suivant =
        type3('BT /T 1000 Tf ($chaine) Tj ET', '/Font << /T $suivant 0 R >>');
  }
  return finir(p, '/Font << /T $suivant 0 R >>',
      'BT /T 12 Tf 72 600 Td ($chaine) Tj ET');
}

/// Contenu de page volumineux (sous le plafond de 32 Mio) : [n] répétitions
/// de [motif], compressées.
Uint8List grosContenu(String motif, int n) {
  final s = squelette();
  final p = s.pdf;
  final ops = latin1.encode('BT /F1 12 Tf 72 720 Td ($marqueur) Tj ET\n'
      '${motif * n}');
  final z = zlib.encode(ops);
  final c = p.add('<< /Length ${z.length} /Filter /FlateDecode >>', z);
  p.set(4, '<< /Length 0 >>', <int>[]);
  p.set(
      3,
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] '
      '/Resources << /Font << /F1 5 0 R >> >> /Contents $c 0 R >>');
  return p.bytes();
}

/// Motif de pavage dense : cellule de [pas] points, contenant du texte,
/// sur toute la page.
Uint8List pavageDense(double pas, {bool texte = true}) {
  final s = squelette();
  final p = s.pdf;
  final ops = texte ? 'BT /F1 1 Tf (x) Tj ET' : '0 0 0.5 0.5 re f';
  final c = latin1.encode(ops);
  final m = p.add(
      '<< /Length ${c.length} /PatternType 1 /PaintType 1 /TilingType 1 '
      '/BBox [0 0 $pas $pas] /XStep $pas /YStep $pas '
      '/Resources << /Font << /F1 5 0 R >> >> >>',
      c);
  return finir(
      p, '/Pattern << /M0 $m 0 R >>', '/Pattern cs /M0 scn 0 0 612 792 re f');
}

/// Même motif dense, appliqué au remplissage du texte.
Uint8List pavageDenseTexte(double pas) {
  final s = squelette();
  final p = s.pdf;
  final c = latin1.encode('0 0 0.5 0.5 re f');
  final m = p.add(
      '<< /Length ${c.length} /PatternType 1 /PaintType 1 /TilingType 1 '
      '/BBox [0 0 $pas $pas] /XStep $pas /YStep $pas /Resources << >> >>',
      c);
  return finir(p, '/Pattern << /M0 $m 0 R >>',
      'BT /Pattern cs /M0 scn /F1 600 Tf 0 100 Td (WWWW) Tj ET');
}

/// Tous les cas, par nom.
Map<String, Uint8List Function()> cas() {
  final c = <String, Uint8List Function()>{};
  // Témoin : le squelette seul doit être lu.
  c['temoin'] = () => finir(squelette().pdf, '', '');
  for (final pg in pieges.entries) {
    for (final ct in conteneurs.entries) {
      c['piege_${pg.key}_${ct.key}'] = () {
        final p = squelette().pdf;
        final x = ct.value(p, pg.value(p));
        return finir(p, x.ressources, x.ops);
      };
    }
  }
  for (final (k, m) in [(5, 10), (6, 10), (7, 8), (7, 10), (7, 15), (8, 8)]) {
    c['eventail_formulaires_${k}x$m'] = () => eventailFormulaires(k, m);
  }
  for (final (k, m) in [(4, 20), (5, 15), (6, 10), (7, 8), (8, 6)]) {
    c['eventail_type3_${k}x$m'] = () => eventailType3(k, m);
  }
  // Famille tirée au hasard (graine fixe) : éventails de formulaires de
  // profondeur 3 à 8 et de largeur 2 à 20.
  final r = Random(graine);
  for (var i = 0; i < 8; i++) {
    final k = 3 + r.nextInt(6);
    final m = 2 + r.nextInt(19);
    c['hasard_${i}_formulaires_${k}x$m'] = () => eventailFormulaires(k, m);
  }
  c['gros_traits_30Mo'] = () => grosContenu('0 0 m 1 1 l S\n', 2300000);
  c['gros_texte_30Mo'] = () => grosContenu('(A) Tj\n', 4300000);
  c['gros_q_30Mo'] = () => grosContenu('q\n', 15000000);
  c['gros_tj_30Mo'] = () => grosContenu('[(A) -1 (B)] TJ\n', 1900000);
  c['pavage_dense_texte_0.1'] = () => pavageDense(0.1);
  c['pavage_dense_texte_0.01'] = () => pavageDense(0.01);
  c['pavage_dense_trait_0.01'] = () => pavageDense(0.01, texte: false);
  c['pavage_remplit_texte_0.01'] = () => pavageDenseTexte(0.01);
  return c;
}

Future<void> main(List<String> args) async {
  final tous = cas();
  switch (args) {
    case ['liste']:
      tous.keys.forEach(print);
    case ['ecrire', final dossier]:
      Directory(dossier).createSync(recursive: true);
      for (final e in tous.entries) {
        File('$dossier/${e.key}.pdf').writeAsBytesSync(e.value());
      }
    case ['cas', final nom]:
      final pdf = tous[nom]!();
      final chrono = Stopwatch()..start();
      final r = ingestPdf(pdf);
      chrono.stop();
      final verdict = switch (r) {
        IngestRefused(:final code) => 'refus:$code',
        IngestedText(:final text) =>
          text.contains(marqueur) ? 'lu' : 'lu_sans_marqueur',
      };
      stdout.writeln('$verdict\t${chrono.elapsedMilliseconds}\t'
          '${ProcessInfo.maxRss ~/ (1024 * 1024)}\t${pdf.length}');
    case ['tout', ...final reste]:
      final delai = reste.isNotEmpty ? int.parse(reste[0]) : 20;
      final memoireMo = reste.length > 1 ? int.parse(reste[1]) : 3000;
      final filtre = reste.length > 2 ? RegExp(reste[2]) : null;
      for (final nom in tous.keys) {
        if (filtre != null && !filtre.hasMatch(nom)) continue;
        stdout.writeln('$nom\t${await _enfant(nom, delai, memoireMo)}');
      }
    default:
      stderr.writeln('usage : liste | tout [délai_s] [mémoire_Mo] [filtre] '
          '| ecrire <dossier> | cas <nom>');
      exitCode = 64;
  }
}

/// Lance un cas dans un processus séparé, tué au-delà de [delai] secondes
/// ou de [memoireMo] Mo de mémoire résidente (relevée dans /proc).
Future<String> _enfant(String nom, int delai, int memoireMo) async {
  final script = Platform.script.toFilePath();
  final compile = !script.endsWith('.dart');
  final proc = await Process.start(
      compile ? Platform.resolvedExecutable : Platform.executable,
      compile ? ['cas', nom] : [script, 'cas', nom]);
  final sortie = proc.stdout.transform(utf8.decoder).join();
  unawaited(proc.stderr.drain<void>());
  final chrono = Stopwatch()..start();
  var pointe = 0;
  String? tue;
  final sonde = Timer.periodic(const Duration(milliseconds: 50), (_) {
    final rss = _rssMo(proc.pid);
    if (rss > pointe) pointe = rss;
    if (rss > memoireMo && tue == null) {
      tue = 'MEMOIRE>${memoireMo}Mo';
      proc.kill(ProcessSignal.sigkill);
    } else if (chrono.elapsed.inSeconds >= delai && tue == null) {
      tue = 'SANS_FIN>${delai}s';
      proc.kill(ProcessSignal.sigkill);
    }
  });
  final code = await proc.exitCode;
  sonde.cancel();
  final texte = (await sortie).trim();
  if (tue != null) return '$tue\t${chrono.elapsedMilliseconds}\t$pointe\t-';
  if (code != 0) {
    return 'ECHEC($code)\t${chrono.elapsedMilliseconds}\t$pointe\t-';
  }
  return texte;
}

int _rssMo(int pid) {
  try {
    for (final l in File('/proc/$pid/status').readAsLinesSync()) {
      if (l.startsWith('VmRSS:')) {
        return int.parse(l.split(RegExp(r'\s+'))[1]) ~/ 1024;
      }
    }
  } on FileSystemException {
    // processus terminé
  }
  return 0;
}

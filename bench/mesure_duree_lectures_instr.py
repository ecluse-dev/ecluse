# Instrumente une COPIE jetable de l'arbre : temps exclusif et appels par lecture.
import os
C='packages/ecluse_core/lib/'
R='packages/ecluse_redact/lib/src/ecluse.dart'
open(C+'src/chrono.dart','w').write('''
final Map<String, List<int>> chronos = {};
final List<List<Object>> _pile = [];
final Stopwatch _h = Stopwatch()..start();
void debut(String nom) => _pile.add([nom, _h.elapsedMicroseconds, 0]);
void fin() {
  final [nom as String, t as int, enfants as int] = _pile.removeLast();
  final total = _h.elapsedMicroseconds - t;
  final c = chronos.putIfAbsent(nom, () => [0, 0]);
  c[0] += total - enfants;
  c[1] += 1;
  if (_pile.isNotEmpty) _pile.last[2] = (_pile.last[2] as int) + total;
}
T chrono<T>(String nom, T Function() f) {
  debut(nom);
  try {
    return f();
  } finally {
    fin();
  }
}
''')
s=open(C+'ecluse_core.dart').read()
s=s.replace("export 'src/detection/detection_result.dart';","export 'src/chrono.dart';\nexport 'src/detection/detection_result.dart';")
open(C+'ecluse_core.dart','w').write(s)
p=C+'src/detection/ecluse_engine.dart'; s=open(p).read()
s=s.replace("import '../entity.dart';","import '../chrono.dart';\nimport '../entity.dart';")
old="      final results = await detector.detect(text);\n"
assert old in s
s=s.replace(old,"      debut(detector.name);\n      final results = await detector.detect(text);\n      fin();\n")
s=s.replace("    final resolved = resolveOverlaps(all);","    final resolved = chrono('resolveOverlaps', () => resolveOverlaps(all));")
open(p,'w').write(s)

s=open(R).read()
def entoure(expr, nom, attendu=None):
    """Entoure chaque appel `expr(...)` par chrono, parenthèses équilibrées."""
    global s
    i=0; n=0
    while True:
        i=s.find(expr,i)
        if i<0: break
        # ignore la définition
        ligne=s[s.rfind('\n',0,i)+1:i]
        if ligne.strip().startswith(('static','//','///')) or s[i-1].isalnum() or s[i-1]=='_':
            i+=len(expr); continue
        j=i+len(expr); prof=1
        while prof:
            prof+= {'(':1,')':-1}.get(s[j],0); j+=1
        appel=s[i:j]
        neuf=f"chrono('{nom}', () => {appel})"
        s=s[:i]+neuf+s[j:]; i+=len(neuf); n+=1
    assert n, expr
    print(nom,n)
for expr,nom in [
 ('const EtablissementDetector(lectureAjoutee: true).detect(','etablissement_lecture_ajoutee'),
 ('const IdentifiantCleInvalideDetector().detect(','cle_invalide'),
 ('const IdentifiantOcrDetector().detect(','identifiant_ocr'),
 ('const NirCleInvalideDetector().detect(','nir_cle_fausse'),
 ('const NirCleInvalideDetector(coupuresLibres: true)\n                .detect(','nir_cle_fausse_coupures'),
 ('const ZeroDeTeteDetector().detect(','zero_de_tete'),
 ('const TelephoneDateOcrDetector().detect(','telephone_date_ocr'),
 ('const IdentifiantOcrSansLibelleDetector().detect(','identifiant_ocr_sans_libelle'),
 ('const MetierPatronymeDetector().detect(','metier_patronyme'),
 ('_emailsDictes(','emails_dictes'),
 ('_suitesAbimees(','suites_abimees'),
 ('_mentionsDesPaires(','mentions_des_paires'),
 ('extensionNomAdditive(','extension_nom'),
 ('_nomsApresCiviliteAbregee(','civilite_abregee'),
 ('patronymesDeTableau(','patronymes_de_tableau'),
 ('_vueDeDetection(','vue_de_detection'),
 ('unionAdditive(','union_additive'),
 ('_avecEtablissementsAjoutes(','ajout_additif'),
]:
    if expr in s: entoure(expr,nom)
    else: print('ABSENT',nom)
open(R,'w').write(s)

s=open(R).read()
old="final dictees = await _detecterNombresDictes("
assert s.count(old)==1
s=s.replace(old,"debut('nombres_dictes');\n    final dictees = await _detecterNombresDictes(")
i=s.index("    final surLeTexteEtDictees = dictees.isEmpty")
s=s[:i]+"    fin();\n"+s[i:]
k=s.index("static Future<List<DetectedEntity>> _detecterBase(")
i=s.index("    final (vue, positions) = chrono('vue_de_detection'",k)
s=s[:i]+"    debut('lecture_complete');\n    fin();\n"+s[i:]
# Un appel dont un argument contient `await` ne peut pas entrer dans une
# fermeture synchrone : il n'est pas chronométré.
i=0
while True:
    i=s.find("chrono('",i)
    if i<0: break
    a=s.index("() => ",i)+6; j=i+len("chrono("); prof=1
    while prof:
        prof+={'(':1,')':-1}.get(s[j],0); j+=1
    appel=s[a:j-1]
    if 'await ' in appel:
        s=s[:i]+appel+s[j:]
    i+=5
open(R,'w').write(s)

# Le programme de mesure affiche en plus la part de chaque lecture.
m=open('bench/mesure_duree_lectures.dart').read()
m=m.replace("import 'package:ecluse_redact/ecluse_redact.dart';","import 'package:ecluse_core/ecluse_core.dart' show chronos;\nimport 'package:ecluse_redact/ecluse_redact.dart';")
m=m.replace("  final durees = <int>[];","  chronos.clear();\n  final durees = <int>[];")
i=m.rindex('}')
m=m[:i]+"""  final total = durees.reduce((a, b) => a + b);
  final tries = chronos.entries.toList()
    ..sort((a, b) => b.value[0] - a.value[0]);
  for (final c in tries) {
    stdout.writeln('L;$profil;$pages;${c.key};'
        '${(100 * c.value[0] / total).toStringAsFixed(1)};'
        '${c.value[1] ~/ passages}');
  }
}
"""
os.makedirs('packages/ecluse_redact/.dart_tool/m998',exist_ok=True)
open('packages/ecluse_redact/.dart_tool/m998/mesure_instr.dart','w').write(m)

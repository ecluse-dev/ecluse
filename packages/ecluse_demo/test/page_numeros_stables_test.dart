import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1821 : « Personne 3 » ne devient pas « Personne 4 » quand un mot est
/// masqué à la main. Le moteur réel masque, les vraies fonctions de
/// `web/index.html` numérotent, sous Node. Noms inventés.
final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      maskedText;
}

void main() {
  final html = File('web/index.html').readAsStringSync();

  String fonction(String nom) {
    final debut = html.indexOf('function $nom(');
    expect(debut, isNonNegative, reason: 'fonction $nom absente');
    return html.substring(debut, html.indexOf('\n  }', debut) + 4);
  }

  String constante(String nom, String fin) {
    final debut = html.indexOf('const $nom = ');
    expect(debut, isNonNegative, reason: 'constante $nom absente');
    return html.substring(debut, html.indexOf(fin, debut) + fin.length);
  }

  Map<String, Object?> etat(ApercuPropose a) => {
        'masque': a.pret.masque.maskedText,
        'retenues': [
          for (final e in a.pret.masque.entities)
            {'type': e.type.name, 'start': e.start, 'end': e.end}
        ],
      };

  /// Étiquette montrée pour chaque valeur, vérification après vérification.
  List<Map<String, String>> montrees(
      String texte, List<Map<String, Object?>> etats) {
    final r = Process.runSync(
        'node',
        [
          '-e',
          '''
${constante('FORME_JETON', ';\n')}
${constante('ETIQUETTES_EN_MOTS', '};')}
let numerosMontres = null;
${fonction('jetonsDuTexte')}
${fonction('numerotation')}
${fonction('gardeLesNumeros')}
${fonction('valeursRetenues')}
const texte = ${jsonEncode(texte)};
let avant = null;
const sorties = [];
for (const apres of ${jsonEncode(etats)}) {
  if (avant) gardeLesNumeros(avant, apres);
  avant = apres;
  sorties.push(Object.fromEntries(
    valeursRetenues(texte, apres.masque, apres.retenues)
      .map((l) => [l.valeur, l.etiquette.replace('\\u00a0', ' ')])));
}
console.log(JSON.stringify(sorties));
'''
        ],
        stdoutEncoding: utf8,
        stderrEncoding: utf8);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    return [
      for (final m in jsonDecode(r.stdout as String) as List)
        (m as Map).cast<String, String>()
    ];
  }

  /// Vérifie [texte], puis ajoute les [mots] un par un ; l'envoi du dernier
  /// état doit rendre le texte exact et garder le même masque à l'écran.
  Future<List<Map<String, String>>> joue(
      String texte, List<String> mots) async {
    // Numérotation décalée de la démo servie : les jetons changent à chaque
    // vérification.
    final service = RedactService(_Echo(), numerotationDecalee: Random(1821));
    final ajouts = <AjoutManuel>[];
    final etats = <Map<String, Object?>>[];
    late ApercuPropose dernier;
    for (var i = 0; i <= mots.length; i++) {
      if (i > 0) {
        final debut = texte.indexOf(mots[i - 1]);
        ajouts.add(
            AjoutManuel(debut, debut + mots[i - 1].length, EntityType.nom));
      }
      dernier = await service
          .propose(texte, instruction: 'Résume.', ajouts: [...ajouts]);
      etats.add(etat(dernier));
    }
    final r = await service.processApercu(
        dernier.apercuId, const DecisionApercu(),
        text: texte, instruction: 'Résume.');
    expect(r.restoredText, texte);
    expect(r.maskedText, etats.last['masque']);
    return montrees(texte, etats);
  }

  const connus = 'Mme Julie Zorbel voit M. Paul Vexin.';
  const cle = 'Votre voisine Tassvaux garde les clés.';

  for (final (cas, texte) in [
    ('avant', '$cle $connus'),
    ('entre', 'Mme Julie Zorbel part. $cle M. Paul Vexin reste.'),
    ('après', '$connus $cle'),
  ]) {
    test('ajout $cas les noms déjà montrés : leurs numéros restent', () async {
      final [avant, apres] = await joue(texte, ['Tassvaux']);
      expect(avant.keys, isNot(contains('Tassvaux')));
      expect(avant.values.toSet(), {'Personne 1', 'Personne 2'});
      expect(apres, {...avant, 'Tassvaux': 'Personne 3'});
    });
  }

  test('deux ajouts de suite : aucun numéro repris ni changé', () async {
    const texte = 'Votre voisine Quorvaux attend. $cle $connus';
    final [un, deux, trois] = await joue(texte, ['Tassvaux', 'Quorvaux']);
    expect(deux, {...un, 'Tassvaux': 'Personne 3'});
    expect(trois, {...deux, 'Quorvaux': 'Personne 4'});
  });

  test('deux écritures d\'un même nom gardent leurs numéros', () async {
    const texte = '$cle M. Anselme Crouzillat vient. M. Crouzillat part.';
    final [avant, apres] = await joue(texte, ['Tassvaux']);
    expect(avant.values.toSet(), {'Personne 1', 'Personne 1.2'});
    expect(apres, {...avant, 'Tassvaux': 'Personne 2'});
  });

  test('une nouvelle vérification repart de 1', () {
    expect(fonction('ouvrirApercu'), contains('numerosMontres = null;'));
  });
}

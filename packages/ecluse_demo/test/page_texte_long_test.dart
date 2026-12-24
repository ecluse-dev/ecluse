import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// P2-1068 (décision 287) : la démo accepte 500 000 caractères, mais un long
/// texte est lent à traiter. Au-delà de 40 000 caractères, la page le dit
/// avant l'envoi, sans rien refuser. Ce test exécute la vraie fonction
/// `majTexteLong` de `web/index.html` sous Node, avec un DOM simulé ; la
/// saisie au clavier et le téléphone sont rejoués dans la PR avec Chromium.
void main() {
  final html = File('web/index.html').readAsStringSync();
  const message = 'Texte long : le traitement peut prendre plusieurs minutes.';

  /// Corps complet d'une fonction nommée du script de la page.
  String fonction(String nom) {
    final debut = html.indexOf('function $nom(');
    expect(debut, isNonNegative, reason: 'fonction $nom absente');
    var profondeur = 0;
    for (var i = html.indexOf('{', debut); i < html.length; i++) {
      if (html[i] == '{') profondeur++;
      if (html[i] == '}' && --profondeur == 0) {
        return html.substring(debut, i + 1);
      }
    }
    fail('fonction $nom non fermée');
  }

  /// Contenu de la ligne après chaque longueur de [longueurs], dans l'ordre.
  List<Object?> affiche(List<int> longueurs) {
    final seuil = RegExp(r'const SEUIL_TEXTE_LONG = \d+;').stringMatch(html);
    expect(seuil, isNotNull);
    final script = '''
const champ = { value: '' };
const ligne = { textContent: '' };
const document = {
  getElementById: (id) => id === 'free-text' ? champ : id === 'texte-long' ? ligne : null,
};
$seuil
${fonction('majTexteLong')}
console.log(JSON.stringify(${jsonEncode(longueurs)}.map((n) => {
  champ.value = 'a'.repeat(n);
  majTexteLong();
  return ligne.textContent;
})));
''';
    final r = Process.runSync('node', ['-e', script]);
    expect(r.exitCode, 0, reason: 'node a échoué : ${r.stderr}');
    return jsonDecode(r.stdout as String) as List<Object?>;
  }

  test('le message paraît à 40 001 caractères, pas à 40 000', () {
    expect(affiche([0, 40000, 40001, 500000]), ['', '', message, message]);
  });

  test('le message disparaît quand le texte redevient court', () {
    expect(affiche([40001, 40000]), [message, '']);
  });

  test('la ligne est avant le bouton d\'envoi et annoncée', () {
    final ligne = html.indexOf('<p id="texte-long" role="status"></p>');
    expect(ligne, isNonNegative);
    expect(ligne, lessThan(html.indexOf('id="send-btn"')));
  });

  test('la saisie, un exemple et un fichier mettent la ligne à jour', () {
    final saisie = html.indexOf(
        "getElementById('free-text').addEventListener('input', () => {");
    expect(saisie, isNonNegative);
    expect(html.substring(saisie, saisie + 200), contains('majTexteLong();'));
    // `.value = …` n'émet pas d'événement `input` : les deux chemins qui
    // remplacent le texte par le code appellent la fonction eux-mêmes.
    for (final (nom, affectation) in [
      ('loadSample', '.value = sample.text;'),
      ('ingestFile', '.value = data.text;'),
    ]) {
      final corps = fonction(nom);
      final i = corps.indexOf(affectation);
      expect(i, isNonNegative, reason: nom);
      expect(corps.indexOf('majTexteLong();'), greaterThan(i), reason: nom);
    }
  });
}

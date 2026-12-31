import 'dart:io';

import 'package:test/test.dart';

/// P2-1618 (`agent/specs/P2-1615.md`, § 3 et 5) : la réponse sous
/// l'ouverture et le refus à côté du geste. Lu dans `web/index.html` ; ce qui
/// est à l'écran à 1280 × 800 et 390 × 844 est mesuré au navigateur, dit dans
/// la PR.
void main() {
  final html = File('web/index.html').readAsStringSync();

  int place(String marque) {
    final i = html.indexOf(marque);
    expect(i, greaterThan(0), reason: marque);
    return i;
  }

  String fonction(String nom) {
    final i = place('function $nom(');
    return html.substring(i, html.indexOf('\n  }\n', i));
  }

  test('la réponse suit l\'ouverture, avant les limites', () {
    final ordre = [
      'id="col-ia"',
      'id="reponse"',
      'Votre réponse, avec les vrais noms',
      'id="panel-restored"',
      'Copier la réponse',
      '<summary>Voir ce que l\'IA a écrit</summary>',
      'id="panel-llm"',
      'id="limites"',
    ].map(place).toList();
    expect(ordre, orderedEquals([...ordre]..sort()));
    // Repliée : la réponse avec les étiquettes ne s'ouvre qu'à la demande.
    expect(html, isNot(contains('<details open')));
  });

  test('après l\'envoi la réponse vient à l\'écran, sans focus nouveau', () {
    final f = fonction('renderResult');
    final vue = "getElementById('reponse').scrollIntoView({ block: 'start' })";
    expect(f, contains(vue));
    expect(
        f.indexOf(vue), greaterThan(f.indexOf("actif.tagName === 'BUTTON'")));
    expect('.focus('.allMatches(f), hasLength(1));
  });

  test('le refus est dans la colonne de saisie, avant le champ', () {
    expect(place('id="depot-refus"'), greaterThan(place('id="col-chez"')));
    expect(place('id="depot-refus"'), lessThan(place('id="free-text"')));
    for (final mot in [
      'Ce fichier n\\\'est pas parti.',
      'Rien n\'a été envoyé à l\'IA.',
      'Pourquoi :',
      'Ce que vous pouvez faire',
    ]) {
      expect(html, contains(mot));
    }
  });

  test('le nom du fichier et le motif sont posés en texte, puis retirés', () {
    for (final nom in ['afficheRefusDepot', 'nommeRefus', 'direRefus']) {
      expect(fonction(nom), isNot(contains('innerHTML')), reason: nom);
    }
    final efface = fonction('effaceRefusDepot');
    for (final id in ['refus-fichier', 'refus-motif', 'refus-faire']) {
      expect(efface, contains(id));
    }
  });

  test('après un exemple ou un dépôt, le texte chargé vient à l\'écran', () {
    for (final nom in ['loadSample', 'ingestFile']) {
      expect(fonction(nom), contains('montreTexteCharge();'), reason: nom);
    }
  });
}

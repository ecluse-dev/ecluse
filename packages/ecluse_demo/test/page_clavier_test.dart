import 'dart:io';

import 'package:test/test.dart';

/// P2-1689 (mesure `agent/specs/P2-1654.md`, tâches 1 et 2) : parcourir les
/// exemples au clavier n'efface rien et le focus ne tombe pas sur le corps de
/// page. Lu dans `web/index.html` ; les gestes réels sont rejoués dans la PR
/// avec Chromium.
void main() {
  final html = File('web/index.html').readAsStringSync();

  String bloc(String debut, String fin) {
    final i = html.indexOf(debut);
    expect(i, greaterThan(0), reason: debut);
    return html.substring(i, html.indexOf(fin, i));
  }

  test('une valeur changée au clavier ne charge pas l\'exemple', () {
    final f = bloc("exemples.addEventListener('change'", '\n  });');
    expect(f, contains('if (!exempleAuClavier) return chargeExempleChoisi();'));
    expect('loadSample('.allMatches(html).length, 2,
        reason: 'la déclaration et le seul appel, derrière une validation');
    final k = bloc("exemples.addEventListener('keydown'", '\n  });');
    expect(k, contains("e.key === 'Enter'"));
    expect(html, contains('id="charger-exemple" hidden'));
  });

  test('après l\'attente, le focus est rendu s\'il a été perdu', () {
    expect(bloc('function setBusy(', '\n  }'),
        contains('if (!busy) rendFocus();'));
    final r = bloc('function rendFocus(', '\n  }');
    expect(r, contains('actif !== document.body'));
    expect(r, contains('!e.disabled'));
  });

  test('« Annuler » et « Fermer » envoient le focus à côté', () {
    expect(
        html, contains("() => document.getElementById('send-btn').focus());"));
    expect(bloc("getElementById('refus-fermer').addEventListener", '\n  });'),
        contains("getElementById('browse-btn').focus()"));
  });

  test('un dépôt réussi est annoncé, sans le nom du fichier', () {
    final f = bloc('async function ingestFile(', '\n  }');
    expect(f, contains("setStatus('Fichier chargé : relisez le texte"));
  });
}

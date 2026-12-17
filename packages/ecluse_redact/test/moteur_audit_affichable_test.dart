import 'package:ecluse_audit/ecluse_audit.dart';
import 'dart:io';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_ner/ecluse_ner.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-423 : les sorties du journal (export, AIPD, rapport DPO) ne recopient un
/// moteur que de forme stricte et dont les noms de détecteurs sont connus. Ce
/// test tient la liste de `FormesAudit.detecteursConnus` égale aux détecteurs
/// que livre Écluse : un détecteur ajouté sans mise à jour de la liste ferait
/// afficher « [N detecteurs] » au lieu des noms, sans fuite mais sans l'avoir
/// voulu.
void main() {
  test('chaque détecteur par défaut a un nom connu des sorties', () {
    for (final d in Ecluse.defaultDetectors) {
      expect(FormesAudit.detecteursConnus, contains(d.name), reason: d.name);
    }
  });

  test('les détecteurs des options (maladies rares, prénoms) aussi', () {
    expect(FormesAudit.detecteursConnus,
        containsAll(['maladie_rare', 'prenom_insee']));
  });

  test('la description écrite par Ecluse.redact sort inchangée', () {
    final defaut = Ecluse.descriptionMoteur();
    expect(FormesAudit.moteurAffichable(defaut), defaut);
    final court =
        Ecluse.descriptionMoteur(Ecluse.defaultDetectors.take(5).toList());
    expect(court, contains('[nir,'));
    expect(FormesAudit.moteurAffichable(court), court);
  });

  test(
      'un détecteur d\'application nommé comme une personne : compté seulement',
      () {
    final d = LegacyDetectorAdapter(NirDetector(), DetectorTier.structural,
        name: 'liste-Vautrin.Odile');
    final desc = Ecluse.descriptionMoteur([Ecluse.defaultDetectors.first, d]);
    // P2-651 : le nom n'est plus écrit ; `moteurAffichable` garde pourtant le
    // même effet sur un journal plus ancien, qui l'aurait recopié.
    expect(desc, 'ecluse_redact 0.2.0 [2 detecteurs]');
    expect(FormesAudit.moteurAffichable(desc), desc);
    final ancien = 'ecluse_redact 0.2.0 [nir,liste-Vautrin.Odile]';
    final affiche = FormesAudit.moteurAffichable(ancien);
    expect(affiche, 'ecluse_redact 0.2.0 [2 detecteurs]');
    expect(affiche, isNot(contains('Vautrin')));
  });

  test('les détecteurs des autres paquets (ner, finess, adeli, secret)',
      () async {
    final ner = await NerDetector.load();
    for (final d in [
      ner,
      FinessDetector(),
      AdeliDetector(),
      SecretDetector()
    ]) {
      expect(FormesAudit.detecteursConnus, contains(d.name), reason: d.name);
    }
  });

  test('un journal normal avec NerDetector sort comme avant, noms compris',
      () async {
    final ner = await NerDetector.load();
    // La liste complète dépasse 200 caractères : `Ecluse` écrit alors déjà
    // « [N detecteurs] » seul, sur main comme ici.
    final complete =
        Ecluse.descriptionMoteur([...Ecluse.defaultDetectors, ner]);
    expect(FormesAudit.moteurAffichable(complete), complete);
    final court =
        Ecluse.descriptionMoteur([...Ecluse.defaultDetectors.take(4), ner]);
    expect(court, contains('nir,rpps,iban'));
    expect(court, endsWith(',ner]'));
    expect(FormesAudit.moteurAffichable(court), court);
  });

  // Garde contre l'oubli : tout nom de détecteur écrit comme littéral dans le
  // `lib/` d'un paquet du dépôt (`String get name => '…'` ou `name: '…'`) doit
  // être connu des sorties du journal. Un paquet livré qui ajoute un détecteur
  // fait échouer ce test tant que `FormesAudit.detecteursConnus` n'est pas à
  // jour (P2-423, décision 73).
  test('tout nom de détecteur littéral des paquets du dépôt est connu', () {
    final racine = Directory.current.parent; // packages/
    final motif = RegExp(r"(?:String get name\s*=>|\bname:)\s*'([^']+)'");
    final vus = <String>{};
    for (final paquet in racine.listSync().whereType<Directory>()) {
      final lib = Directory('${paquet.path}/lib');
      if (!lib.existsSync()) continue;
      for (final f in lib.listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        for (final m in motif.allMatches(f.readAsStringSync())) {
          vus.add(m[1]!);
        }
      }
    }
    expect(vus, containsAll(['nir', 'ner', 'finess', 'adeli', 'secret']));
    expect(vus.difference(FormesAudit.detecteursConnus), isEmpty,
        reason: 'noms absents de detecteursConnus');
  });
}

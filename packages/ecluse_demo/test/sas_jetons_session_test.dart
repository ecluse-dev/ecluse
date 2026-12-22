import 'dart:convert';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// Défauts A et B du sas : un jeton déjà donné à Claude ne doit jamais
/// désigner une autre personne, et un patronyme déjà masqué dans la session
/// ne doit pas repartir en clair. Noms fictifs, horloge virtuelle.
void main() {
  late DateTime maintenant;
  late SasStore store;

  setUp(() {
    maintenant = DateTime.utc(2026, 12, 22, 9);
    store = SasStore(maintenant: () => maintenant);
  });

  group('A : un numéro déjà donné n\'est jamais réattribué', () {
    test('après expiration de la session', () async {
      final avant = await store.redact('s1', 'M. Jean Dupont est présent.');
      expect(avant.text, '[NOM_1] est présent.');

      // 61 min sans requête : la table est effacée (P2-647). Claude, lui, a
      // toujours « [NOM_1] » dans son contexte.
      maintenant = maintenant.add(const Duration(minutes: 61));
      final apres = await store.redact('s1', 'Mme Alice Martin part.');

      expect(apres.text, isNot(contains('[NOM_1]')),
          reason: '[NOM_1] désignait Jean Dupont pour Claude');
      // Un ancien [NOM_1] cité par Claude ne doit pas devenir Alice Martin.
      final (restaure, nonRestaures) =
          store.existing('s1')!.restore('Le dossier de [NOM_1].');
      expect(restaure, isNot(contains('Alice')));
      expect(restaure, 'Le dossier de [NOM_1].');
      expect(nonRestaures.map((j) => '${j.type}_${j.numero}'), ['NOM_1']);
    });

    test('après fermeture ou éviction de la session', () async {
      final petit = SasStore(maxSessions: 1, maintenant: () => maintenant);
      await petit.redact('a', 'M. Jean Dupont est présent.');
      petit.ferme('a');
      expect((await petit.redact('a', 'Mme Alice Martin part.')).text,
          isNot(contains('[NOM_1]')));
      await petit.redact('b', 'M. Hugo Roux arrive.'); // évince « a »
      expect((await petit.redact('a', 'Mme Léa Garnier part.')).text,
          isNot(anyOf(contains('[NOM_1]'), contains('[NOM_2]'))));
    });

    test('sans aléa (tests), les numéros partent de 1', () async {
      expect((await store.redact('s1', 'M. Jean Dupont est présent.')).text,
          '[NOM_1] est présent.');
    });
  });

  group('B : un patronyme déjà masqué ne repasse pas en clair', () {
    /// Masque [premier] puis [suivant] dans une même session ; vérifie que
    /// [suivant] ne contient plus aucun des [mots] et se restaure à
    /// l'identique.
    Future<String> suite(
        String premier, String suivant, List<String> mots) async {
      final un = await store.redact('s1', premier);
      for (final m in mots) {
        expect(un.text, isNot(contains(m)), reason: 'premier texte');
      }
      final deux = await store.redact('s1', suivant);
      for (final m in mots) {
        expect(deux.text, isNot(contains(m)), reason: '« $m » en clair');
      }
      final (restaure, nonRestaures) = store.existing('s1')!.restore(deux.text);
      expect(restaure, suivant);
      expect(nonRestaures, isEmpty);
      return deux.text;
    }

    test('civilité puis patronyme seul', () async {
      await suite(
          'Rendez-vous avec M. Kowalski.', 'contact: Kowalski', ['Kowalski']);
    });

    group('formes de civilité, de particule et de tiret', () {
      /// Comme [suite], dans une session neuve par appel.
      Future<void> cas(
          String premier, String suivant, List<String> mots) async {
        store = SasStore(maintenant: () => maintenant);
        await suite(premier, suivant, mots);
      }

      test('titre en capitales : « DR KOWALSKI »', () async {
        await cas('DR KOWALSKI est là.', 'contact: Kowalski',
            ['Kowalski', 'KOWALSKI']);
      });

      test('« Mr. » et « Mr »', () async {
        await cas('Mr. Kowalski est là.', 'contact: Kowalski', ['Kowalski']);
        await cas('Mr Kowalski est là.', 'contact: Kowalski', ['Kowalski']);
      });

      test('nom de naissance : « Mme Martin née Kowalski »', () async {
        await cas('Mme Martin née Kowalski est là.', 'contact: Kowalski',
            ['Kowalski']);
      });

      test('particule élidée, apostrophe droite ou typographique', () async {
        for (final premier in [
          'Mme Anne d\'Artigues est là.',
          'Mme Anne d’Artigues est là.',
        ]) {
          for (final suivant in [
            'contact: Artigues',
            'contact: d\'Artigues',
            'contact: d’Artigues',
          ]) {
            await cas(premier, suivant, ['Artigues']);
          }
        }
      });

      test('nom composé à tiret insécable (U+2011)', () async {
        await cas(
            'Mme Anne Durand‑Lefèvre est là.', 'contact: Lefèvre', ['Lefèvre']);
      });

      test(
          'civilité en capitales (« MME », « MONSIEUR ») : le nom est retenu, '
          'la civilité ni retenue ni masquée ensuite', () async {
        const ensuite = 'Rappeler Mme ou Monsieur demain, et Madame aussi.';
        final temoin = (await SasStore().redact('t', ensuite)).text;
        for (final premier in [
          'MME KOWALSKI est là.',
          'MONSIEUR KOWALSKI est là.',
        ]) {
          await cas(premier, 'contact: Kowalski', ['Kowalski']);
          expect((await store.redact('s1', ensuite)).text, temoin,
              reason: premier);
        }
      });
    });

    test(
        'limite documentée : un nom seul derrière un libellé (« Nom : ») '
        'n\'est pas détecté, donc rien n\'est retenu', () async {
      // L'étiquette seule est ambiguë (« Nom : Aspirine », LIMITES.md, P2-36) :
      // le moteur laisse ce nom en clair dès le premier texte, et la session
      // n'a aucune valeur à retenir. Ce test casse si le détecteur change.
      for (final libelle in ['Nom', 'Patient', 'Résident', 'Salarié']) {
        final id = 'l-$libelle';
        expect((await store.redact(id, '$libelle : Kowalski')).text,
            '$libelle : Kowalski');
        expect((await store.redact(id, 'contact: Kowalski')).text,
            'contact: Kowalski');
      }
    });

    test('nom en capitales avant le prénom', () async {
      await suite('Patient : KOWALSKI Paul', 'contact: Kowalski', ['Kowalski']);
    });

    test('nom composé : en entier ou une seule de ses parties', () async {
      await suite('Mme Anne Durand-Lefèvre est arrivée.',
          'contact: Durand-Lefèvre', ['Durand', 'Lefèvre']);
      final partie = await store.redact('s1', 'Rappeler Lefèvre demain.');
      expect(partie.text, isNot(contains('Lefèvre')));
    });

    test('nom à particule : le nom masqué, la particule jamais retenue',
        () async {
      await suite(
          'M. Hugo de La Fontaine arrive.', 'contact: Fontaine', ['Fontaine']);
      // « La » n'est pas un patronyme : il reste en clair ailleurs.
      expect((await store.redact('s1', 'La réunion commence.')).text,
          'La réunion commence.');
    });

    test(
        'noms refusés comme patronymes (initiale, sigle) : écartés un par un, '
        'la session continue', () async {
      final handler = buildSasHandler(store: store);
      for (final texte in [
        'Appel de M. Paul K. ce matin.',
        'Mme EVA arrive.',
        'Rendez-vous avec M. Kowalski.',
      ]) {
        final (code, _) = await _masque(handler, texte);
        expect(code, 200, reason: texte);
      }
      final (code, masque) = await _masque(handler, 'contact: Kowalski');
      expect(code, 200);
      expect(masque, isNot(contains('Kowalski')),
          reason: 'les noms valides restent retenus');
      // Un sigle clinique écrit seul n'est pas devenu un nom.
      final (_, eva) = await _masque(handler, 'Douleur EVA à 3.');
      expect(eva, 'Douleur EVA à 3.');
    });

    test(
        'un nom détecté seul, sans civilité ni second mot, n\'est pas retenu '
        '(un faux positif ne se propage pas)', () async {
      // « Contact » en tête de ligne est parfois pris pour un nom : faux
      // positif existant du détecteur (corpus de dossiers réaliste, graine 42).
      // Il ne doit pas devenir un patronyme masqué dans toute la session.
      const premier = 'Rendez-vous reporté à la demande de Madame Aurélie '
          'Testard ; une nouvelle date sera proposée.\n'
          'Contact : 04.65.71.88.82\n';
      expect(
          (await store.redact('s1', premier)).text, isNot(contains('Contact')),
          reason: 'faux positif existant, hors de ce test');
      const suivant = 'Le point d\'étape est reporté.\n'
          'Contact : ecrire@example.fr\n';
      final numeros = RegExp(r'_\d+\]');
      final seul = (await SasStore().redact('t', suivant)).text;
      expect((await store.redact('s1', suivant)).text.replaceAll(numeros, ']'),
          seul.replaceAll(numeros, ']'));
    });

    test('les patronymes retenus sont effacés avec la table', () async {
      await store.redact('s1', 'Rendez-vous avec M. Kowalski.');
      store.ferme('s1');
      // Session neuve : « Kowalski » seul n'est plus un nom connu. Rien ne
      // reste de l'ancienne session (ni table ni patronymes).
      expect((await store.redact('s1', 'contact: Kowalski')).text,
          'contact: Kowalski');
    });
  });
  test(
      'C (contrat du moteur) : un « [NOM_1] » littéral lu dans un fichier '
      'revient via [LITTERAL_n] sans être signalé non restauré', () async {
    await store.redact('s1', 'M. Jean Dupont est présent.'); // [NOM_1] connu
    const fichier = 'Exemple de jeton : [NOM_1] (gabarit).';
    final lu = await store.redact('s1', fichier);
    expect(lu.text, isNot(contains('[NOM_1]')));
    expect(lu.text, contains('[LITTERAL_'));
    // Claude réécrit le fichier avec ce qu'il a lu.
    final (ecrit, nonRestaures) = store.existing('s1')!.restore(lu.text);
    expect(ecrit, fichier);
    expect(nonRestaures, isEmpty);
  });
}

Future<(int, String)> _masque(Handler handler, String texte) async {
  final reponse = await handler(Request(
    'POST',
    Uri.parse('http://127.0.0.1:8787/v1/redact'),
    body: jsonEncode({'session': 's1', 'text': texte}),
    headers: {'content-type': 'application/json', 'host': '127.0.0.1:8787'},
  ));
  final corps = await reponse.readAsString();
  if (reponse.statusCode != 200) return (reponse.statusCode, corps);
  return (200, (jsonDecode(corps) as Map<String, dynamic>)['text'] as String);
}

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// Fonction interne au paquet : importée par son chemin source.
import 'package:ecluse_redact/src/heuristics/casse.dart';

/// P2-337 : le détecteur des noms écrits en minuscules s'applique aussi quand
/// `casseDuTexte` rend `ordinaire` (piste B de `agent/specs/P2-334.md`).
///
/// Pourquoi : un mot à initiale capitale hors début de phrase (« à Dijon »,
/// « au Centre hospitalier », « à la Résidence Les Tilleuls ») fait rendre
/// `ordinaire` à `casseDuTexte`. `NameDetector` cherche alors des noms à
/// capitale, `NomMinusculesDetector` se tait, et un nom écrit en minuscules
/// reste entièrement en clair, sans entité ni avertissement (règle 4 : échec
/// silencieux ; P2-334 : 120 documents sur 120 pour chacune des trois formes).
///
/// Chemin : `Ecluse.redact` (ce que reçoit le LLM). Textes synthétiques,
/// écrits pour ce test.
void main() {
  const formes = {
    'commune': 'à Dijon',
    'type d\'établissement': 'au Centre hospitalier',
    'nom d\'établissement': 'à la Résidence Les Tilleuls',
    'mot à capitale après « à »': 'à Hôpital',
  };

  group('Ecluse.redact : nom en minuscules à côté d\'un mot à capitale', () {
    formes.forEach((forme, lieu) {
      test('$forme : prénom et patronyme masqués', () async {
        final t = 'Rdv avec m. julien chevrier $lieu lundi.';
        expect(casseDuTexte(t), CasseTexte.ordinaire, reason: t);
        final r = await Ecluse.redact(t);
        expect(r.maskedText, isNot(contains('julien')), reason: t);
        expect(r.maskedText, isNot(contains('chevrier')), reason: t);
      });

      test('$forme : prénom + patronyme sans civilité', () async {
        final t = 'Compte rendu : olivier perrot $lieu.';
        expect(casseDuTexte(t), CasseTexte.ordinaire, reason: t);
        final r = await Ecluse.redact(t);
        expect(r.maskedText, isNot(contains('olivier')), reason: t);
        expect(r.maskedText, isNot(contains('perrot')), reason: t);
      });
    });

    test('la restauration rend le texte d\'origine', () async {
      const t = 'Rdv avec m. julien chevrier à Dijon lundi.';
      final r = await Ecluse.redact(t);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    });

    test('offsets : les entités pointent sur le texte d\'origine', () async {
      const t = 'Rdv avec m. julien chevrier à Dijon lundi.';
      final r = await Ecluse.redact(t);
      for (final e in r.entities) {
        expect(t.substring(e.start, e.end), e.value);
      }
    });
  });

  group('Ecluse.redact : élision collée à une capitale', () {
    // « jusqu'Atelier » est un seul mot pour le détecteur (l'apostrophe en fait
    // partie) : le nom l'absorbe. La capitale qui suit l'élision est celle du
    // mot, pas celle du nom : le nom reste lu comme écrit en minuscules.
    for (final t in [
      "Rdv avec m. hugo benali jusqu'Atelier lundi.",
      "Retour de m. paul roux jusqu'Unité demain matin.",
      "Rdv avec m. hugo benali jusqu'Atelier à Dijon lundi.",
    ]) {
      test(t, () async {
        final r = await Ecluse.redact(t);
        expect(r.maskedText, isNot(contains('benali')));
        expect(r.maskedText, isNot(contains('roux')));
        expect(r.maskedText, isNot(contains('hugo')));
        expect(r.maskedText, isNot(contains('paul')));
      });
    }
  });

  group('Ecluse.redact : le nom absorbe un mot voisin à capitale', () {
    // Le détecteur prolonge un nom de deux mots au plus après le prénom : sans
    // garde, « sofia benali Établissement » devenait une seule entité, rejetée
    // pour sa capitale, et le nom restait en clair. Le nom est tronqué devant
    // le mot à capitale, qui reste en clair (ce n'est pas un nom).
    for (final (t, mot) in [
      (
        'Retour de mme sofia benali Établissement demain matin.',
        'Établissement'
      ),
      ('Retour de m. karim diallo Hôpital demain matin.', 'Hôpital'),
      ('Retour de dr inès garcia Unité demain matin.', 'Unité'),
    ]) {
      test(t, () async {
        final r = await Ecluse.redact(t);
        for (final n in [
          'sofia',
          'benali',
          'karim',
          'diallo',
          'inès',
          'garcia'
        ]) {
          expect(r.maskedText, isNot(contains(n)), reason: t);
        }
        expect(r.maskedText, contains(mot),
            reason: 'le mot voisin est conservé');
      });
    }

    test('mot à capitale sur le 2e mot : laissé à NameDetector, pas masqué ici',
        () async {
      // « julien Chevrier » (prénom en minuscules, patronyme capitalisé) reste
      // en clair, sur `main` aussi : limite connue (`LIMITES.md` § 5.2.4). La
      // garder entière masquait des communes (« habite Saint-Martin ») et des
      // débuts de phrase (« Suivi : 51943 a. Rapport »).
      const t = 'Retour de m. julien Chevrier à Dijon lundi.';
      final r = await Ecluse.redact(t);
      expect(r.entities.where((e) => e.type == EntityType.nom), isEmpty);
    });
  });

  group('Ecluse.redact : pas de masquage à tort en casse ordinaire', () {
    for (final t in [
      // Mesure P2-337 (corpus QI adversarial, 13 documents sur 400).
      'M. Reynaud, 72 ans, habite Saint-Martin. Un contact a eu lieu.',
      'Mme Lefèvre, 77 ans, habite Saint-Denis. Un point suit.',
      // Corpus « mots neutres » (7 documents sur 31 200).
      'Suivi : 51943 à. Rapport transmis a la Direction.',
      'Suivi : 12846 a. Voir la note du service Qualite.',
    ]) {
      test(t, () async {
        final r = await Ecluse.redact(t);
        final noms = r.entities.where((e) => e.type == EntityType.nom);
        // Le nom de personne de tête (« M. Reynaud ») reste masqué ; rien
        // d'autre que lui n'est un nom.
        for (final n in noms) {
          expect(n.value, isNot(contains('Saint')), reason: t);
          expect(n.value, isNot(contains('Rapport')), reason: t);
          expect(n.value, isNot(contains('Voir')), reason: t);
        }
      });
    }
  });

  group('Ecluse.redact : une civilité collée à un chiffre n\'en est pas une',
      () {
    // « 3M » (nom d'un syndrome) lu en minuscules donne le mot « m » : civilité
    // de monsieur, et le mot suivant passait pour un nom (mesure
    // `run_maladies_rares_bench`, 0 -> 1 phrase sur 300 sans personne).
    for (final t in [
      'Formation sur Syndrome 3M proposée à toute l’équipe.',
      'Atelier à Dijon : mesure 5m agréée par le service.',
    ]) {
      test(t, () async {
        final r = await Ecluse.redact(t);
        expect(r.maskedText, t);
      });
    }
  });

  group('Ecluse.redact : ce qui ne change pas', () {
    test('un nom écrit avec ses capitales garde le même masquage', () async {
      const t = 'Rdv avec M. Julien Chevrier à Dijon lundi.';
      final r = await Ecluse.redact(t);
      expect(r.maskedText, isNot(contains('Chevrier')));
      expect(r.maskedText, isNot(contains('Julien')));
      // Une seule entité nom : pas de doublon avec le détecteur en minuscules.
      expect(r.entities.where((e) => e.type == EntityType.nom).length, 1);
    });

    test('texte ordinaire sans nom : rien masqué', () async {
      const t = 'Le patient a été reçu à Dijon par le Centre hospitalier. '
          'Il sera revu lundi.';
      final r = await Ecluse.redact(t);
      expect(r.maskedText, t);
      expect(r.entities, isEmpty);
    });

    test('mots courants qui sont aussi des prénoms : pas de masquage',
        () async {
      // « rose pâle » (faux ami suivi d'un adjectif) à côté d'un mot à capitale.
      const t = 'Examen à Dijon : peau rose pâle, humeur claire.';
      final r = await Ecluse.redact(t);
      expect(r.maskedText, t);
    });

    test('mot à capitale seul, pas de nom en minuscules : rien masqué',
        () async {
      const t = 'Transfert vers le Centre hospitalier de Dijon demain.';
      final r = await Ecluse.redact(t);
      expect(r.entities.where((e) => e.type == EntityType.nom), isEmpty);
    });
  });

  group('Ecluse.redact : aucune valeur du texte dans les avertissements', () {
    test('les avertissements ne citent ni le prénom ni le patronyme', () async {
      const t = 'Rdv avec m. julien chevrier à Dijon lundi.';
      final r = await Ecluse.redact(t);
      final w = r.warnings.join(' ');
      expect(w, isNot(contains('julien')));
      expect(w, isNot(contains('chevrier')));
    });
  });
}

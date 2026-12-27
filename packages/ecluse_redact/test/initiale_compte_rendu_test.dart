import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1321 : « J. Nom » à une place de personne d'un compte rendu. Lignes et
/// témoins inventés, tirés de listes fixes (ni hasard ni graine). Les témoins
/// ont été écrits avant la règle.

/// 25 patronymes : inventés, mots courants, composés, à particule.
const _noms = [
  'Quorvaux', 'Brissolet', 'Valtremont', 'Ombrecourt', 'Delmarec', //
  'Kervadiou', 'Sarrazac', 'Montivel', 'Petit', 'Boulanger', 'Marchand',
  'Berger', 'Masson', 'Meunier', 'Brun', 'Rivière', 'Renard', 'Baron',
  'Sage', 'Moulin', 'Le Gall', 'Du Plessis', 'Roy-Lambert', 'Da Silva',
  'Ferrolac',
];

const _initiales = 'ABCDEFGHJKLMNPRSTVY';

/// Huit places : `{n}` reçoit « J. Nom ».
const _places = [
  'Présents :\n- {n}\n',
  'Excusés :\n- {n} (comptable)\n',
  'Relevé de décisions :\n- {n} : préparer le planning.\n',
  'Présents :\nTrésorier : {n}\n',
  'Relevé de décisions :\n- Relancer le prestataire. Responsable : {n}\n',
  'Relevé de décisions :\n- Réserver la salle → {n} (pour le 3/03)\n',
  'Absents excusés : {n}.\n',
  'Présents\nNom\tFonction\n{n}\tSecrétaire\n',
];

/// 25 mots de document, sans personne.
const _mots = [
  'Annexe', 'Budget', 'Calendrier', 'Devis', 'Effectifs', 'Formation', //
  'Garderie', 'Horaires', 'Inventaire', 'Logistique', 'Moulin', 'Nettoyage',
  'Organisation', 'Planning', 'Qualité', 'Restauration', 'Sécurité',
  'Travaux', 'Urbanisme', 'Vacances', 'Chaufferie', 'Toiture', 'Subvention',
  'Archivage', 'Transport',
];

/// Huit mises en page sans personne, dans un document qui a des présents.
/// `{n}` reçoit « X. Mot », `{m}` la lettre suivante.
const _temoins = [
  'Annexes :\n- {n}\n',
  'Salle : {n}\n',
  'Lieu : bâtiment {n}\n',
  'Ordre du jour :\n{n}\n{m}\n',
  'Documents joints :\n- {n}\n',
  'Relevé de décisions :\n- {n} : à mettre à jour.\n- {m} : à voter.\n',
  'Objet : {n}\n',
  'Relevé de décisions :\n- Déposer le dossier → salle {n}\n',
];

const _entete = 'Compte rendu du 3 mars 2026\nPrésents : M. Durand\n\n';

void main() {
  test('200 places de personne : aucun patronyme en clair', () async {
    final enClair = <int>[];
    var i = 0;
    for (final place in _places) {
      for (final nom in _noms) {
        final initiale = _initiales[i % _initiales.length];
        final texte = _entete + place.replaceAll('{n}', '$initiale. $nom');
        final r = await Ecluse.redact(texte);
        if (r.maskedText.contains(nom)) enClair.add(i);
        i++;
      }
    }
    expect(i, 200);
    expect(enClair, isEmpty, reason: 'numéros des lignes en clair');
  });

  test('une liste de présents en A. puis B. reste masquée', () async {
    final r = await Ecluse.redact(
        '${_entete}Présents :\n- A. Quorvaux\n- B. Delmarec\n');
    expect(r.maskedText, isNot(contains('Quorvaux')));
    expect(r.maskedText, isNot(contains('Delmarec')));
  });

  test('sans titre de compte rendu, rien de plus', () {
    const detecteur = InitialeLibelleDetector();
    expect(detecteur.detect('- Réserver la salle → J. Quorvaux\n'), isEmpty);
  });

  // La lecture complète en masque déjà sur `main` (ordre du jour, « → salle ») :
  // le témoin porte sur ce que cette règle ajoute.
  test('200 témoins sans personne : la règle en prend 2 % au plus', () {
    const detecteur = InitialeLibelleDetector();
    final touches = <int>[];
    var i = 0;
    for (final temoin in _temoins) {
      for (final mot in _mots) {
        final suivant = _mots[(_mots.indexOf(mot) + 1) % _mots.length];
        final texte = _entete +
            temoin
                .replaceAll('{n}', 'A. $mot')
                .replaceAll('{m}', 'B. $suivant');
        if (detecteur.detect(texte).any((e) => e.start >= _entete.length)) {
          touches.add(i);
        }
        i++;
      }
    }
    expect(i, 200);
    expect(touches.length, lessThanOrEqualTo(4),
        reason: 'numéros des témoins pris');
  });

  test('une liste lettrée aux libellés de plusieurs mots reste lisible',
      () async {
    const t = 'Relevé de décisions\n- A. Achat du four\n- B. Peinture\n'
        '- C. Portail';
    expect((await Ecluse.redact(t)).maskedText, t);
  });
}

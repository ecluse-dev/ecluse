/// Titres et mentions communs aux rendus de l'export (P2-441, mise en œuvre de
/// `agent/specs/P2-420.md` avec les arbitrages de la décision 80).
///
/// Ce fichier ne dépend d'aucun rendu : `audit_export.dart` (`toTexte`,
/// `mentionsAudit`), `aipd_rendu.dart` et `rapport_dpo.dart` (le pied) y
/// lisent les mêmes constantes, pour qu'une phrase d'honnêteté ne puisse pas
/// exister en trois états.
library;

/// Les trois rubriques du modèle d'AIPD de la CNIL (référence :
/// `agent/specs/P2-419-reference-cnil.md`), dans l'ordre du modèle. Seuls
/// ces trois titres sont repris : aucun texte du modèle n'est recopié (licence
/// présumée CC BY-ND 4.0 FR, spec P2-420 § 0).
const String titreRubriqueContexte = 'Étude du contexte';
const String titreRubriquePrincipes = 'Étude des principes fondamentaux';
const String titreRubriqueRisques =
    'Étude des risques liés à la sécurité des données';

/// Les trois titres, dans l'ordre.
const List<String> titresRubriques = [
  titreRubriqueContexte,
  titreRubriquePrincipes,
  titreRubriqueRisques,
];

/// Titre du quatrième bloc (plan d'action, avis, validation). **Titre propre à
/// Écluse**, volontairement sans numéro de rubrique : le plan du guide de la
/// CNIL n'a pas été relu au-delà des trois titres ci-dessus (décision 80).
const String titreComplements = 'Compléments à la charge du responsable';

/// Mention de la décision 73, **une seule définition** : aucune valeur tirée des
/// textes ; les nombres sont ceux que l'application a écrits. Présente dans
/// `mentionsAudit` (donc dans `toJson`, `toTexte` et les deux rendus d'AIPD) et
/// dans le pied du rapport DPO. Elle ne contient pas la formule « à valider par
/// le responsable de traitement » : les tests de l'AIPD comptent celle-ci.
const String mentionValeursEtNombres =
    'Aucune valeur tirée des textes traités n\'est recopiée dans le journal : '
    'des comptes, des types, des versions et une empreinte chaînée. Les nombres affichés '
    '(comptes, versions) sont ceux que l\'application a écrits dans le journal ; '
    'une application qui détourne l\'API peut y écrire des nombres '
    'arbitraires. Voir LIMITES.md, « canaux numériques composables du journal '
    'd\'audit ».';

/// Limite propre à l'alignement sur les rubriques de la CNIL.
const String mentionAlignement =
    'Ce document suit les rubriques du modèle de la CNIL ; il ne reprend pas '
    'son texte et n\'a pas été validé par elle.';

/// Référence du modèle suivi. **Sans millésime** : l'édition du PDF n'est pas
/// établie (décision 80, point 1) ; le titre, la date de consultation et le
/// renvoi à la fiche de référence suffisent.
const String referenceModeleCnil =
    'Modèle suivi : CNIL, « Analyse d\'impact relative à la protection des '
    'données (AIPD) 2 : les modèles », consulté le 08/12/2026 '
    '(référence : agent/specs/P2-419-reference-cnil.md).';

/// Légende des origines et du vocabulaire. « Appel » est le mot du rapport DPO
/// (décision 70) : une entrée du journal est un appel à Écluse, pas un envoi au
/// LLM.
const String legendeAipd =
    'Légende : E = fait mesuré dans le journal ; T = texte type ; '
    'R = case laissée vide. Une entrée du journal = un appel à Écluse (pas '
    'un envoi au LLM). Les numéros et intitulés courts des cases (1.2, 2.1, '
    '3.2…) sont des libellés de repérage.';

/// Ce que `toTexte` ne contient pas, par rubrique : les cases **R** de la
/// table de la spec P2-420 § 3. Une ligne par rubrique, sous le préfixe
/// [horsJournal].
const String horsJournal = 'Hors journal, au responsable de traitement :';

const Map<String, String> horsJournalParRubrique = {
  titreRubriqueContexte: 'description, finalités et enjeux, destinataires, '
      'durées de conservation.',
  titreRubriquePrincipes: 'fondement des finalités, information et droits '
      'des personnes, sous-traitance et transferts hors UE.',
  titreRubriqueRisques: 'autres mesures organisationnelles, disparition de '
      'données.',
};

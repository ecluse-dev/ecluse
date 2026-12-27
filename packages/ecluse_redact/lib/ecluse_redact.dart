/// Pseudonymisation réversible pour Écluse.
///
/// ```dart
/// import 'package:ecluse_redact/ecluse_redact.dart';
///
/// void main() async {
///   final result = await Ecluse.redact('M. Jean Dupont, né le 1 janvier 1980.');
///   print(result.maskedText); // [NOM_1], né le [DATE_NAISSANCE_1].
///   print(Ecluse.restore(result.maskedText, result.mapping));
///   // M. Jean Dupont, né le 1 janvier 1980.
/// }
/// ```
library;

export 'src/ecluse.dart' hide seLitCommeUnMot;
export 'src/generalisation.dart';
export 'src/generalisation_dates.dart';
export 'src/heuristics/adresse_detector.dart';
export 'src/heuristics/commune_detector.dart';
export 'src/heuristics/date_etendue_detector.dart';
export 'src/heuristics/date_naissance_detector.dart';
export 'src/heuristics/email_detector.dart';
export 'src/heuristics/etablissement_detector.dart';
export 'src/heuristics/heure_detector.dart';
export 'src/heuristics/identifiant_detector.dart';
export 'src/heuristics/initiale_libelle_detector.dart';
export 'src/heuristics/maladie_rare_detector.dart';
export 'src/heuristics/name_detector.dart';
export 'src/heuristics/minuscules_recapitalise_detector.dart';
export 'src/heuristics/nom_minuscules_detector.dart';
export 'src/heuristics/organisation_detector.dart';
export 'src/heuristics/pays_detector.dart';
export 'src/heuristics/prenom_insee_detector.dart';
export 'src/heuristics/tableau_csv.dart' show TableauAmbiguException;
export 'src/heuristics/telephone_detector.dart';
export 'src/heuristics/zero_de_tete_detector.dart';
export 'src/redact_result.dart';
export 'src/risque.dart';
export 'src/samples.dart';
export 'src/table_de_correspondance.dart';
export 'src/tokenizer.dart' show entityTypeLabel;

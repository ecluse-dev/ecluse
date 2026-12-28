/// Mots ordinaires écrits à la main (P2-1515, décision 359), en minuscules sans
/// accent. Le générateur de `vocabulaire_courant.dart` ne les trouve pas, et le
/// relancer rendrait lisibles d'autres mots sans rapport. Aucun n'est une clé
/// ni une partie de clé des fichiers de l'Insee : `vocabulaire_ecrit_test.dart`
/// les relit. N'ajouter un mot qu'après ce contrôle.
const Set<String> vocabulaireEcrit = {
  'amicalement',
  'bises',
  'bisous',
  'cordialement',
  'ergotherapie',
  'evaluation',
  'hydratation',
  'isolement',
  'kinesitherapie',
  'podologue',
  'respectueusement',
  'suspendue',
  'urgent',
  'vacante',
};

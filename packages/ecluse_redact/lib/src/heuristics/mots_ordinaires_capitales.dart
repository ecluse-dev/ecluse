/// P2-1075 : mots ordinaires qu'un texte en capitales laisse à la fin d'un nom
/// (« M. QUORVAUX REFUSE », « MME VAURELEC CONSTIPÉE »).
///
/// Pourquoi deux listes : les verbes sont ceux que le moteur connaît déjà, avec
/// leurs participes, futurs et pluriels formés par la terminaison ; ceux qui
/// sont aussi un patronyme ou un prénom de l'INSEE sont écartés un à un dans
/// [formesPortees]. Un test confronte les deux listes aux fichiers : un mot
/// rendu lisible n'est jamais un nom porté.
library;

/// États, rôles, lieux et moments d'un écrit de soin ou de bureau.
final Set<String> etatsRolesEtLieux =
    ('absent absente accueil agité agitée aide-soignant aide-soignante alité '
            'alitée angoissé angoissée anxieuse anxieux apaisé apaisée après '
            'après-midi assis assise aujourd\'hui autonome beaucoup brancardier '
            'bénévole calme calmement cardiologie chaleureusement chambre chute '
            'confus confuse conscient consciente constipé constipée consultation '
            'content contente correctement couloir demain dialyse difficilement '
            'dimanche doucement douleurs douloureuse douloureux dénutri dénutrie '
            'dépendant dépendante déshydraté déshydratée désorienté désorientée '
            'endormi endormie enfin ergothérapeute essoufflé essoufflée fatigué '
            'fatiguée fébrile gériatrie hier hospitalisation hospitalisé '
            'hospitalisée incontinent incontinente infirmier infirmière inquiet '
            'inquiète jeudi kinésithérapeute lundi mardi matin mercredi midi '
            'mutique mécontent mécontente nausées normalement nuit opposant '
            'opposante orthophoniste paisiblement patient patiente pharmacie '
            'psychiatre psychiatrie psychologue psychomotricien psychomotricienne '
            'radiologie rapidement repas réfectoire résident résidente rééducation '
            'salle salon samedi secrétaire soignant soignante soir sommeil '
            'somnolent somnolente stable stagiaire toilette traitement tremblant '
            'tremblante triste urgences vendredi vertiges vomissements à éducateur '
            'éducatrice épuisé épuisée établissement')
        .split(' ')
        .toSet();

/// Sans accents, en minuscules : formes présentes dans le fichier INSEE des
/// patronymes (30 naissances ou plus) ou des prénoms. Elles restent masquées.
final Set<
    String> formesPortees = ('abime agit aidee aider aime aimee ajuste allonge appelle arrache '
        'arranger arrive attache baigne baisse bavent bavera beaucoup bloque '
        'boit bouge bouger branche brancher brode broder brosse brule bruler '
        'cache cachera calme casse cassera cesse chambre chante cherit choisit '
        'choque choquer cite citee clame clament clamer cloue compare compte '
        'conseille content contente controle corriger couche couloir coupe '
        'coupee court coute couter cramponne creve crie crier cuisine danse '
        'decolle defend degage dejeune demain demande demeure depasse deplace '
        'depose deranger designe dessine detaille detailler detruit devance '
        'devine dimanche dine dinee diner doit donne donnee donner dort '
        'doucement douche doucher doute dresse echappe ecrement equipe espere '
        'esquive estime etale etame exauce exaucee exile expedie fabrique fache '
        'fait fatigue fausse fausser ferme ferment fete figer flatte flatter '
        'font forme forment fouille fouillee fouiller freine gagne gagner garde '
        'gardent gardera gene genee gener gere gerent gerer goute gratte guerit '
        'hausser heurte heurter humilier hurle hurler inquiete jette jetter '
        'jeudi joue juge jure laisse laisser lave leche lecher leve levee '
        'levent lever lister litra loge loger lundi mange manger manifeste '
        'manque marche marcher mardi marque marquer matin melange melanger '
        'menacer mendie mene mener mercredi merite met metra miaule midi mis '
        'mixe monte montera montre mouille mouiller nagera nie nier nomme '
        'nommer note nourrit obliger offre oublie oublier ouvre paier parier '
        'parle part partage partie passe passera patient patiente paye payer '
        'peigne peigner penche pencher pense pensee perdu pese picore pister '
        'plait pleut plier pompe pompee porte porter pose poser pousse pratique '
        'prie prier pris prise prononce propose prouve prouvee prouvent quitte '
        'rabat rale range rangee ranger ranime rate ravit redoute refait regle '
        'relier reluquer remache remis remise remonte rendu renoue repond '
        'ressent ressort reste retourne retrouve reve reveille reveiller revenu '
        'rever rigole saigne sait salle salon samedi sauve sauvee sauvent '
        'secoue seme sement semer sent senti serre serree sert signe signer '
        'soir sommeil sort souffre souhaite soulage soulager soumet sourit '
        'stable stresser subit suffit surveille tarde termine tire tirera tombe '
        'touche toucher tourne tranche trancher travaille tremble trompe '
        'trouble trouve va valide vant vara vaut veille veiller vendra vendredi '
        'vient vit vivent vole')
    .split(' ')
    .toSet();

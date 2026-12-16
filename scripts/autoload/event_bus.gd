extends Node
## Signaux globaux uniquement : les systèmes se parlent sans se connaître.

## L'or du joueur a changé (valeur actuelle).
signal gold_changed(gold: BigNumber)
## Une amélioration a été achetée ; `milestone` vaut vrai si un palier ×2 vient d'être franchi.
signal upgrade_bought(id: StringName, level: int, milestone: bool)
## Les objectifs affichés ont changé (progression ou nouvel objectif).
signal objectives_changed
## Un objectif vient d'être rempli.
signal objective_completed(text: String, reward: BigNumber)
## Le nombre de perles a changé (valeur actuelle).
signal pearls_changed(pearls: int)
## Un talent de l'arbre du village vient d'être acheté (nouveau niveau).
signal talent_bought(id: StringName, level: int)
## Le joueur s'est installé à un spot de pêche.
signal spot_joined(spot_name: String)
## Une espèce passe un rang de collection (1 = Bronze … 4 = Diamant).
signal collection_rank_up(fish: FishData, rank: int)
## Une prise vient d'être comptée (valeur versée).
signal fish_caught(fish: FishData, value: BigNumber, perfect: bool)
## Une run commence (or et améliorations remis à zéro).
signal run_started
## Le marchand a changé (achat, vente, relance, offre) : son panneau se met à jour.
signal shop_changed
## Un objet vient d'agir (ex. « Plume de héron : +1 lancer ») : message près du bouchon.
signal item_triggered(id: StringName, text: String)
## Qualité graphique changée (GameOptions.level()) : éclairage et herbe s'adaptent.
signal graphics_changed
## Une manche commence (numéro 1, 2…).
signal round_started(round: int)
## Le nombre de lancers restants a changé.
signal casts_changed(left: int)
## Fin d'une manche : bilan (voir RunState.end_round).
signal round_ended(report: Dictionary)
## Fin de la run (gagnée ou perdue) : récapitulatif (voir RunState.summary).
signal run_ended(summary: Dictionary)
## La partie vient d'être chargée ou réinitialisée.
signal game_loaded
## Une sauvegarde vient d'être écrite.
signal game_saved

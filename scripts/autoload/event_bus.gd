extends Node
## Signaux globaux uniquement : les systèmes se parlent sans se connaître.

## L'or du joueur a changé (valeur actuelle).
signal gold_changed(gold: BigNumber)
## Le contenu de la bourriche a changé.
signal creel_changed(count: int, capacity: int)
## Une prise a été gardée dans la bourriche (entrée enregistrée).
signal fish_stored(entry: Dictionary)
## Une prise a été relâchée faute de place.
signal fish_released(fish: FishData)
## Une vente a eu lieu au stand.
signal fish_sold(amount: BigNumber, count: int)
## Une amélioration a été achetée ; `milestone` vaut vrai si un palier ×2 vient d'être franchi.
signal upgrade_bought(id: StringName, level: int, milestone: bool)
## Les objectifs affichés ont changé (progression ou nouvel objectif).
signal objectives_changed
## Un objectif vient d'être rempli.
signal objective_completed(text: String, reward: BigNumber)
## Le joueur s'est installé à un spot de pêche.
signal spot_joined(spot_name: String)
## Une espèce passe un rang de collection (1 = Bronze … 4 = Diamant).
signal collection_rank_up(fish: FishData, rank: int)
## Les compteurs de pitié ont changé.
signal pity_changed
## La partie vient d'être chargée ou réinitialisée.
signal game_loaded
## Le contenu du vivier ou le rythme des aides a changé.
signal tank_changed
## Une aide automatique vient d'attraper un poisson (pour l'animer dans le décor).
signal helper_caught(id: StringName, fish: FishData)
## Une sauvegarde vient d'être écrite.
signal game_saved

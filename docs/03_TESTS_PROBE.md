# FarmPilotProbe : tests en jeu

Testeur : le joueur. Statut actuel : testé hors jeu, non testé en jeu.

## Installation (macOS)

1. Ferme le jeu.
2. Décompresse l'archive.
3. Copie le dossier `FarmPilotProbe` dans `/Applications/World of Warcraft/_forever_/Interface/AddOns`. Ce chemin est à confirmer. Dans l'application Battle.net : roue dentée à côté de Jouer, puis Afficher dans le Finder.
4. Lance le jeu. `/reload` ne détecte pas un nouvel add-on.
5. Tape `/fpp`.

## Règles

- Les mesures passives se font seules, pendant que tu joues.
- Un clic sur un bouton déclenche une action de jeu au plus.
- « Oui » signifie que l'hypothèse écrite sur la ligne est vraie. « X » efface la ligne.
- Survole une ligne pour lire la preuve.
- Si le jeu propose de désactiver l'add-on après une action bloquée, choisis Ignorer. C'est un résultat attendu.

## Passage 1 : ville, 10 actions

| # | Hyp. | Action | Résultat attendu |
|---|---|---|---|
| 1 | H19 | Connecte-toi. Quitte complètement le jeu. Relance. Tape `/fpp` | H19 VRAIE, chargement n° 2 ou plus. Si H19 reste INDETERMINE au second lancement, réponds Non : arrêt du projet et alerte |
| 2 | H20 | Bouton « ReloadUI » | H20 VRAIE. L'interface ne se recharge pas |
| 3 | H25 | Ouvre la carte du monde. Bouton « Repère carte » | Carte lisible, carré orange au centre : Oui. Sinon : Non |
| 4 | H11 | Bouton « Repère minimap » | Carré orange qui pulse : Oui |
| 5 | H23 | Bouton « Message » | Code 0. Reste INDETERMINE jusqu'au donjon |
| 6 | H18 | Aucune | H18 FAUSSE, avec ton rang de Crochetage |
| 7 | H5 | Ouvre le courrier avec une vente HV conclue de 10 pa ou plus | Taux affiché |
| 8 | H29 | Courrier ouvert, bouton « Relever vente », trois fois | Une vente relevée par clic |
| 9 | H27 | Place un objet bon marché et non lié au premier emplacement du sac à dos. Ouvre l'HV. « Poster test HV » : le premier clic affiche le prix, le second poste. Puis « Annuler test HV », deux clics | H27 VRAIE. Le dépôt est perdu |
| 10 | H26 | Ouvre le vendeur du marché noir, si tu y as accès | Prix et stock du Lotus noir. -1 = illimité |

## Passage 2 : extérieur, 7 actions

| # | Hyp. | Action | Résultat attendu |
|---|---|---|---|
| 11 | H10 | Déplace-toi, tape `/fpp` | H10 VRAIE |
| 12 | H3 | Active Find Herbs, puis Find Minerals | H3 VRAIE si l'un coupe l'autre |
| 13 | H12 | Survole un point du radar sur la minimap | La preuve de H12 cite le nœud : Oui |
| 14 | H21 | Bouton « Ciblage souple ». Approche-toi d'un nœud. Puis reclique pour rétablir tes réglages | H21 VRAIE, avec le nom et l'identifiant |
| 15 | H13 | Bouton « Journal combat ». Tue une créature | H13 VRAIE |
| 16 | H2, H32 | Garde la créature ciblée pendant et après le combat. Tue-la | Statut affiché |
| 17 | H6, H15, H16 | Camouflage, vol à la tire réussi. Recommence sur la même cible pour provoquer un échec | Statuts affichés |

## Passage 3 : BRD, 8 actions

| # | Hyp. | Action | Résultat attendu |
|---|---|---|---|
| 18 | H22 | Avant d'entrer, pose un repère sur la carte du monde et suis-le | Repère natif visible |
| 19 | H1, H17, H22 | Entre. Attends 5 secondes. Tape `/fpp` | Statuts affichés |
| 20 | H7, H8, H9 | Ouvre la carte. Bouton « Repère carte » | H7 seule. Réponds sur H8 et H9 |
| 21 | H14 | Cible une créature | H14 VRAIE attendue |
| 22 | H24 | « Mémoriser cible ». Change de cible. Reviens. « Comparer cible » | H24 FAUSSE attendue |
| 23 | H23 | Bouton « Message » | Code 11, H23 VRAIE |
| 24 | H15, H31 | Vol à la tire, puis ramasse du butin | Statuts affichés |
| 25 | H4 | Enchaîne les entrées dans des instances neuves jusqu'au refus du jeu. À faire un jour de farm normal | Nombre d'entrées au moment du refus |

## Passage 4 : reconnexion

| # | Hyp. | Action | Résultat attendu |
|---|---|---|---|
| 26 | H30 | Quitte, relance, tape `/fpp` | H30 VRAIE si l'identifiant du personnage est stable |

H28 se vérifie hors jeu.

## Transmettre le rapport

1. Bouton « Rapport ».
2. Cmd+A, puis Cmd+C.
3. Colle le texte dans la conversation.

Le rapport ne contient ni ton nom de personnage ni ton royaume. Une info-bulle de minimap (H12) peut contenir le nom d'un joueur survolé. Relis cette ligne avant l'envoi.

## Limites connues du Probe

- H4 compte aussi une rentrée dans la même instance. Seul un compte de 5 exactement est validé automatiquement.
- H7 n'est tranchée que dans BRD. Les autres donjons sont consignés comme observations.
- H27 repose sur un prix volontairement élevé. Une vente reste possible.
- Une mise à jour du jeu remet les résultats à zéro. Les anciens restent dans la sauvegarde.
- Les tests hors jeu simulent le client. Ils ne détectent pas une comparaison faite sur un secret.

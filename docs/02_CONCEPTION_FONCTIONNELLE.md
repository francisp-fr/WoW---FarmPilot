# Conception fonctionnelle de FarmPilot

Version 2, 25 décembre 2026. Statut : **décisions D1 à D5 prises par le joueur**. Aucun code fonctionnel avant le rapport du Probe.
Référence : prompt maître v7, non versionné tant que le dépôt est public. Faits techniques : [01_RESTRICTIONS_CLIENT.md](01_RESTRICTIONS_CLIENT.md).

## 1. Synthèse exécutive

- FarmPilot dit au joueur quoi faire maintenant, avec un chiffre, puis vérifie s'il avait raison.
- Le cœur de valeur est la chaîne : gain attribué, rendement mesuré, action conseillée, écart constaté.
- Décidé : la position reconstruite en donjon est abandonnée. La 1.60.2 ferme la méthode.
- Décidé : un scan HV ciblé passe à l'incrément 2. Sans prix, l'Advisor classe mal.
- Décidé : une base de points Classic est embarquée. Source : Classic-DB, sous GPL v3, intégrée à l'incrément 3.
- Condition d'arrêt : H19 fausse sur le live. Sans persistance, pas de produit.

## 2. Reformulation du besoin

**Problème.** Le joueur ne sait pas ce que rapporte réellement une heure de jeu. Il choisit son activité sans mesure.

**Réponse.** Un registre fiable des gains, un classement des activités sur preuves, une consigne à la fois.

**Hors problème.** Le combat, l'automatisation, la surveillance de joueurs.

## 3. Faits, hypothèses, opinions

**Faits**
- Le client live est en 1.60.1, build 71619. La 1.60.2 est sur le PTR, sans date de sortie annoncée.
- Aucune hypothèse n'est validée en jeu à ce jour.
- L'objectif est de 2 000 à 3 000 po par semaine.

**Hypothèses**
- L'objectif est atteignable. Il n'est appuyé par aucune mesure. À 100 po nettes par heure, il demande 20 à 30 heures par semaine. À 50 po, il en demande 40 à 60.
- Les prix du live sont bas. Des guides citent le Lotus noir entre 5 et 15 po, loin du plafond de 50 po. Ces chiffres varient selon la date et le serveur.
- Le joueur accepte deux semaines de mesure avant un classement fiable.

**Opinions**
- L'objectif doit être recalé après la baseline, pas avant.
- Le plafond du marché noir a peu d'effet aux prix actuels. H26 n'est pas prioritaire.
- Le négoce est le module au plus fort risque de perte réelle. Le jalon après l'incrément 5 est justifié.

## 4. Utilisateurs et cas d'usage

| Profil | Besoin | Priorité |
|---|---|---|
| Rogue 60, plantes et minerai | Choisir entre pickpocket, récolte et donjon | 1 |
| Personnage secondaire du compte | Comparer, stocker, vendre | 2 |
| Autre classe | Même moteur, sans onglet de classe | 3 |
| Membre de guilde ou de groupe | Partager points et circuits | 3 |

| # | Cas d'usage | Déclencheur | Résultat |
|---|---|---|---|
| U1 | Savoir quoi faire | Connexion | Une action chiffrée |
| U2 | Suivre sa session | Pendant le jeu | Or net, rendement, objectif |
| U3 | Récolter | Sortie en extérieur | Points connus, flèche, valeur |
| U4 | Voler à la tire | Entrée en donjon | Tentatives, taux de réussite, coffrets |
| U5 | Vider ses sacs | Sacs à 80 % | Garder, vendre ou poster, par pile |
| U6 | Vendre | Ouverture de l'HV | Prix, pile et durée conseillés |
| U7 | Faire le bilan | Fin de session | Cinq lignes, trois actions |
| U8 | Décider de la semaine | Une fois par semaine | Trois décisions |

## 5. Cartographie fonctionnelle

```
 COLLECTER            QUALIFIER           DÉCIDER            AGIR
 Butin, or      -->                                      
 Récolte        -->   Attribution   -->  Statistiques  -->  Guide
 Pickpocket     -->   (source,           Baseline           (1 action)
 Courrier       -->    confiance)        Advisor        -->  Panneaux
 Prix HV, PNJ   -->   Économie      -->  Planner            (1 clic)
 Temps, lieu    -->                          ^                 |
                                             |                 v
                                             +--- PREUVE : attendu / réel
```

| Bloc | Modules |
|---|---|
| Socle | Core, Compatibility, Database, Events |
| Collecter | Loot, Professions, Classes, Dungeon, Mail, Market, Vendor, Deaths, Hostiles |
| Qualifier | Attribution, Economy, Inventory |
| Décider | Statistics, History, Advisor, Planner |
| Agir | Guide, Navigation, Routes, Alerts |
| Montrer | HUD, Interface, Map, MinimapPins, Visuals, Reports |
| Isolés, désactivables | DungeonPosition, Sync, Trading |

## 6. Parcours

**Session type**
1. Connexion. La carte d'action affiche la première consigne.
2. Le joueur indique son temps disponible. Le Planner ordonne les étapes.
3. Courrier : chaque vente relevée devient un revenu réalisé.
4. Activité : gains attribués, rendement récent et moyen.
5. Alerte de sacs ou de verrouillage : la consigne change.
6. HV : prix conseillé, un clic par enchère.
7. Fin : rapport de session, trois actions pour la suivante.

**Démarrage à froid.** Sans historique, le Guide ne propose que des actions « Données ». Il dit combien de sessions manquent.

**Interruption.** Déconnexion ou rechargement : la session reprend sans écart.

## 7. Dépendances

| Fonction | Exige | Hypothèses bloquantes |
|---|---|---|
| Tout | Base persistante | H19 |
| Rendement par activité | Attribution | H31 en donjon |
| Advisor | Statistiques, trois sessions comparables, prix frais | - |
| Guide | Advisor, Inventory | - |
| Conseils de vente | Scan HV | H27 pour agir, aucune pour conseiller |
| Revenus HV réels | Courrier | H29 pour agir, aucune pour lire |
| Flèche | Position et orientation | H10 |
| Circuits | NodeDB, Navigation | H10 |
| Chrono par cible | Identifiant stable | H24, sinon sous-zone |
| Multi-personnages | Clé de personnage | H30 |
| Partage | Messages | H23 |
| Position en donjon | `C_Navigation` | H22, fermée en 1.60.2 |

**Incohérence relevée.** L'Advisor arrive à l'incrément 2. Le scan HV arrive à l'incrément 5. Entre les deux, plantes et minerais sont valorisés au prix PNJ. Le classement est alors faussé contre la récolte.

## 8. Données par fonction

| Fonction | Données lues | Données conservées |
|---|---|---|
| Attribution | Fenêtre de butin, sacs, or, sorts du joueur | Gain, source, confiance, heure, lieu |
| Économie | Or, courrier, réparations | Écritures : réalisé, estimé, dépense |
| Récolte | Sort de récolte, butin, position | Point, ressource, heure, compétence, origine |
| Pickpocket | Sort, butin, message d'erreur | Tentative, résultat, motif, gain |
| Marché | Résultats HV | Par objet et par jour : minimum, prix bas crédible, médiane, volume |
| Inventaire | Sacs, prix PNJ | Listes KEEP, SELL, REVIEW |
| Donjon | Instance, sous-zone, boss | Run, segments, durée, valeur |
| Décès | Récapitulatif de mort, position du corps | Lieu, heure, cause, confiance |
| Hostiles | Unités visibles documentées | Observation datée. Jamais partagée |
| Guide | Classements | Action, état, attendu, réel |

Règles de schéma :
- Montants en cuivre, entiers. Heures du serveur.
- Une écriture n'a qu'une source. Une écriture n'est jamais modifiée, elle est corrigée par une autre.
- Clé de personnage sans nom de royaume, selon H30.
- Version de schéma et migrations dès l'incrément 1.

## 9. Fonctions à risque

| Fonction | Risque | Probabilité | Impact | Mesure |
|---|---|---|---|---|
| Persistance | H19 fausse | Faible | Bloquant | Test 1 du Probe |
| Position en donjon | API fermée en 1.60.2 | Élevée | Effort perdu | Abandon recommandé |
| Attribution en donjon | Créatures secrètes, messages verrouillés | Élevée | Rendement par créature indisponible | Repli par sous-zone |
| Base statique de points | Points Classic faux sur Forever, licence GPL v3 | Moyenne | Points trompeurs | Origine affichée, contrôle par échantillon, désactivable |
| Panneaux HV | Clic refusé à l'add-on | Faible | Prix conseillé seul | H27, mode dégradé |
| Négoce | Perte d'or réelle | Moyenne | Moyen | Budget, plancher, jalon |
| Signal de récolte | Position révélée en JcJ | Moyenne | Moyen | Guilde et groupe, délai |
| Échantillons faibles | Conseil faux | Élevée au départ | Perte de confiance | Règle des trois sessions |
| Périmètre | 14 incréments, un seul testeur | Élevée | Produit inachevé | Jalon après l'incrément 2 |

Les probabilités sont des opinions.

## 10. Décisions du joueur

| # | Sujet | Décision |
|---|---|---|
| D1 | Abandonner la position reconstruite en donjon | Oui |
| D2 | Scan HV ciblé à l'incrément 2 | Oui |
| D3 | Renoncer à une base de points embarquée | **Non : une base est embarquée** |
| D4 | Un clic par action à l'HV, exception marchand et courrier HV | Oui |
| D5 | Ajouter H30 à H32 au registre | Oui |

### D1. Position reconstruite en donjon (15.4)

- Fait : la 1.60.2 réserve `C_Navigation` au code sécurisé.
- Fait : la section 21.4 interdit de chercher une autre voie vers une donnée fermée sans nouvelle décision du joueur.
- **Recommandation : abandonner.** Livrer la position par salle, le dernier repère franchi et le chronomètre.

### D2. Prix HV avant l'Advisor

- **Recommandation : avancer à l'incrément 2 un scan ciblé** sur les ressources du joueur. L'analyse complète reste à l'incrément 5.
- La récolte et le vol à la tire sont comptés par l'attribution dès l'incrément 1. Leurs écrans arrivent aux incréments 3 et 4.

### D3. Base statique de points

- Recommandation initiale : aucune base. Le joueur l'a refusée.
- Source retenue par le joueur le 26 décembre 2026 : [Classic-DB de CMaNGOS](https://github.com/cmangos/classic-db). Le projet se déclare sous GPL v3 et précise qu'il contient des éléments de Blizzard hors de cette licence.
- Effet : les données embarquées et l'archive qui les contient suivent la GPL v3. Accepté par le joueur (section 3 du prompt).
- Organisation : données dans un dossier séparé de l'archive, sous GPL v3. Code de FarmPilot sous MIT, compatible.
- Limite : données Classic. Les ressources et zones propres à Forever sont absentes. Chaque point est affiché « Classic » jusqu'à une récolte du joueur.
- Écartées : GatherLite (import de Wowhead), pfQuest (dérivé de VMaNGOS, le dépôt de données amont n'affiche aucune licence).
- Contrôle à l'incrément 3 : comparer un échantillon de points aux nœuds réels avant de l'activer par défaut.

### D4. Un clic, une action

- La section 18.5 interdit toute série lancée par un clic.
- Les sections 7.2 et 13 demandent une vente de liste et un relevé groupé en un clic.
- **Recommandation : un clic par action à l'HV.** Exception écrite pour la vente au marchand et le courrier de l'HV, avec récapitulatif.

### D5. Hypothèses H30 à H32

- **Recommandation : les ajouter au registre.** Elles conditionnent l'attribution et le multi-personnages.

## 11. Alternatives d'ensemble

| Option | Avantages | Limites |
|---|---|---|
| A. Trajectoire du prompt sans changement | Aucune décision | Advisor faussé jusqu'à l'incrément 5. Effort perdu sur la position |
| **B. Trajectoire ajustée (D1 à D5)** | Advisor utile dès l'incrément 2. Risque réduit | Incrément 2 plus lourd |
| C. Produit réduit : incréments 1, 2, 5 | Valeur économique rapide | Pas de carte ni de circuits |
| D. Assembler des add-ons existants | Aucun développement | Contraire au principe zéro dépendance. Pas de boucle de preuve |

**Retenue : B**, avec une base de points embarquée. C est le repli si le jalon de l'incrément 2 est négatif.

## 12. Cadre projet

- **Titre.** FarmPilot, pilotage économique du farming sur WoW Forever.
- **Description.** Add-on gratuit, autonome, en code neuf.
- **ROI.** Joueur : or net par heure, mesuré contre la baseline. Aucun ROI chiffré n'est défendable avant deux semaines de mesure.
- **KPI.** Écart d'or réalisé sous 1 %. Gains « Inconnu » sous 5 %. Justesse des conseils par famille. Progression hebdomadaire vers l'objectif.
- **Coûts de build.** Aucune licence, aucun service payant prévu.
- **Coûts de run.** Aucun hébergement. L'application compagnon reste une option.
- **Charge de build.** Développement : l'assistant. Tests en jeu : le joueur, seul. Cette charge est le goulot. Elle sera mesurée sur le Probe.
- **Charge de run.** Une vérification à chaque build du jeu avec le Probe.
- **Acteurs.** Le joueur décide et teste. L'assistant conçoit, développe et teste hors jeu. Blizzard peut fermer une API.

## 13. Trajectoire proposée (option B)

| # | Incrément | Écart avec le prompt | Critère de sortie |
|---|---|---|---|
| 0 | Cadrage | - | Rapport du Probe |
| 1 | Socle | Attribution de la récolte et du vol dès cette étape | Écart d'or sous 1 % sur une session |
| 2 | Décider | + scan HV ciblé | Jalon : l'Advisor est-il utile ? |
| 3 | Récolter | Base Classic sous GPL v3 | Flèche à moins de 5 m |
| 4 | Rogue | - | Chaque tentative qualifiée ou « indéterminée » |
| 5 | Vendre | Scan complet et analyse | Jalon : négoce ? |
| 5b | Négocier | - | Aucune action sans clic |
| 6 | Donjons | Sans position reconstruite | BRD : run, segments, verrouillage |
| 7 à 12 | Inchangés | - | Selon le prompt |

## 14. Incertitudes restantes

| Sujet | Confiance (opinion) | Donnée requise |
|---|---|---|
| Persistance fonctionnelle sur le live | 90 % | Test 1 |
| Mise en vente sur clic | 85 % | Test 9 |
| Fermeture de `C_Navigation` en 1.60.2 finale | 85 % | Build final |
| Attribution fiable en donjon | 50 % | Tests 21 et 24 |
| Objectif de 2 000 à 3 000 po atteignable | Non estimable | Baseline de deux semaines |

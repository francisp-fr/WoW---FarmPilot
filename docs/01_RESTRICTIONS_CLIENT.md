# Étude des restrictions du client

Date : 25 décembre 2026. Incrément 0.
Aucun point de ce document n'est testé en jeu. Le Probe tranche.

## Synthèse

- La source d'interface du client live (1.60.1, build 71619) a été lue. C'est la source principale.
- La 1.60.2, présente sur le PTR (build 71567), **ferme `C_Navigation` aux add-ons**. La position reconstruite en donjon (H22) perd sa méthode à cette mise à jour.
- GatherLite est importé de Wowhead : écarté. Classic-DB de CMaNGOS est sous GPL v3 : candidate, mais ses données portent sur Classic.
- Le nom de royaume est masqué. La clé de personnage de la base de données doit s'en passer.
- La mise en vente, l'annulation et le courrier ne sont pas marqués comme fermés aux add-ons. Le Probe doit le confirmer.

## Niveaux de preuve

| Code | Sens |
|---|---|
| A | Lu dans la documentation générée du client live 1.60.1.71619 |
| P | Lu dans la documentation générée du PTR 1.60.2.71567 |
| B | Mesuré par un tiers sur la bêta (forever-addon-kit, builds 69893 à 70009) |
| C | Annoncé par un site ou un forum. Non audité |

Une documentation générée décrit une intention du client. Elle ne prouve pas le comportement en jeu.

## Faits structurants

| Fait | Preuve | Conséquence |
|---|---|---|
| Client de la famille principale. `WOW_PROJECT_ID` = 1, interface 16001 | B | Aucun test de version sur un seuil |
| Enregistrer un événement inconnu lève une erreur | B | `pcall` sur chaque enregistrement |
| Une valeur secrète ne supporte ni comparaison ni test booléen | B | `issecretvalue` avant toute opération |
| Après 100 erreurs Lua, le client cesse de les transmettre | B | Aucune erreur répétée tolérée |
| Restrictions nommées : combat, rencontre, match JcJ, carte, discussion | A | `Compatibility.lua` écoute `ADDON_RESTRICTION_STATE_CHANGED` |
| L'événement précède l'activation de la restriction | A | Dernière lecture possible avant le verrou |
| `CHAT_MSG_SYSTEM`, `CHAT_MSG_SKILL`, `CHAT_MSG_OPENING` secrets en donjon | A | Ne pas bâtir l'attribution dessus |
| `CHAT_MSG_LOOT` et `CHAT_MSG_MONEY` sans marqueur de secret | A | Voie possible d'attribution en donjon (H31) |
| `UNIT_DIED` et `PARTY_KILL` existent, identité soumise au secret | A | Comptage des morts sans journal de combat (H32) |
| GUID de créatures et d'objets obscurcis depuis le 16 octobre | C | Aucun suivi d'une créature entre sessions |
| `GetRealmName` renvoie une chaîne vide | C | Clé de personnage à tester (H30) |
| `GetInboxInvoiceInfo` renvoie la commission de chaque vente | A (code du courrier natif) | Commission mesurée, pas supposée (H5) |
| `C_TooltipInfo.GetMinimapMouseover` existe | A | Voie native pour H12 |

## Changements prévus en 1.60.2

Date de sortie : non annoncée.

| Changement | Preuve | Effet sur FarmPilot |
|---|---|---|
| `C_Navigation` passe en environnement `SecureOnly`. Seule `GetNextWaypointForMap` reste ouverte | P | `GetFrame` et `GetDistance` disparaissent pour les add-ons. H17 et H22 tombent |
| `NAVIGATION_FRAME_CREATED` ne transmet plus le repère | P | Aucune récupération par l'événement |
| `SetSuperTrackedContent`, `SetSuperTrackedMapPin` et `SetSuperTrackedVignette` restreintes | P | Suivi natif réduit |
| `Minimap:UpdateMouseoverAtPoint` retirée | P | Aucun balayage de la minimap par script |
| `C_Map.GetPlayerMapPosition` inchangée | P | Flèche en extérieur non menacée |

Lecture : Blizzard ferme la position en donjon pour la seconde fois. La première fermeture date du build 71309.

## Hypothèses H1 à H29

« Attendu » est une prévision, pas un résultat.

| # | Attendu | Base | Preuve |
|---|---|---|---|
| H1 | Vraie | Notes publiques. La documentation ne porte aucun marqueur sur `GetPlayerMapPosition` | C |
| H2 | Incertain | Le prédicat d'identité ne précise pas s'il exige le combat | A |
| H3 | Vraie | Sources publiques | C |
| H4 | Inconnu | Aucune source trouvée | - |
| H5 | Vraie, 5 % en HV de faction | Guides. 15 % en HV neutre selon ces guides | C |
| H6 | Vraie | Le secret des sorts exclut le joueur et son familier, sauf sorts marqués | A |
| H7 | Inconnu | Aucune donnée | - |
| H8 | Fausse | Découle de H1 | C |
| H9 | Inconnu | À voir en jeu | - |
| H10 | Vraie | API présentes, sans marqueur de secret | A |
| H11 | Vraie | API présentes | A |
| H12 | Vraie | `GetMinimapMouseover` présente | A |
| H13 | Vraie | `CombatLogGetCurrentEventInfo` absente, événement restreint | A, B |
| H14 | Vraie | Restriction de carte sur l'identité | A, C |
| H15 | Incertain | `GetLootSourceInfo` présente, secret non documenté | B |
| H16 | Vraie | `UI_ERROR_MESSAGE` sans marqueur de secret | A |
| H17 | Fausse | `RequiresPlayerPositionAccess` : aucun retour | A |
| H18 | Fausse | `C_SkillInfo.GetSkillLineInfoByID` présente | A |
| H19 | Vraie | Correctif signalé au build 70009 | C |
| H20 | Vraie | Mesuré en bêta | B |
| H21 | Vraie en extérieur | Événement présent, GUID soumis au secret d'identité | A |
| H22 | Vraie aujourd'hui, fausse en 1.60.2 | `GetFrame` ouverte en 71619, fermée en 71567 | A, P |
| H23 | Vraie | Code retour `AddOnMessageLockdown` | A |
| H24 | Fausse | Découle de H14 | A |
| H25 | Inconnu | À voir en jeu | - |
| H26 | Vraie | Vendeur à prix fixe, 50 po | C |
| H27 | Vraie sur clic | Fonctions « restreintes », non fermées | A |
| H28 | Fausse à ce jour | Un projet tiers attend l'ouverture des données par Blizzard | C |
| H29 | Vraie | Fonctions présentes en bêta | B |

Ajouts validés par le joueur :

| # | Hypothèse | Pourquoi |
|---|---|---|
| H30 | Une clé de personnage stable existe sans nom de royaume | Condition du multi-personnages |
| H31 | Les messages de butin et d'or sont lisibles en instance | Condition de l'attribution en donjon |
| H32 | Les événements de mort de créature sont lisibles | Condition du rendement par créature |

## Provenance des bases de points

| Source | Licence affichée | Provenance réelle | Verdict |
|---|---|---|---|
| GatherLite | Code d'origine en MIT. Distribution en GPL-3.0 ou ultérieure | 30 544 points importés des pages Wowhead Forever par navigateur automatisé. Le journal d'import signale un refus HTTP 405 du site | Ne pas embarquer |
| pfQuest | MIT | Base du projet VMaNGOS. Données Classic | Ne pas embarquer sans vérifier la licence amont |
| Classic-DB (CMaNGOS) | GPL v3 | Base communautaire Classic. Le projet signale des éléments de Blizzard hors GPL | Candidate. Licence à valider par le joueur |
| Questie | Permission requise | Non étudiée | Sur permission écrite |

Une licence ne vaut que pour ce que son auteur possède. Ces add-ons ne possèdent pas leurs coordonnées.
Le joueur a décidé d'embarquer une base. Classic-DB est la seule source étudiée dont les données portent une licence explicite.

## Limites de cette étude

- `forever-addon-dev` (imperial64) : dépôt introuvable sur GitHub. Non étudié. Il est cité par `forever-addon-kit`.
- warcraft.wiki.gg et curseforge.com : bloqués par le réseau de l'environnement. Non lus.
- Les add-ons de la section 4 du prompt ne sont pas étudiés. Chacun le sera avant l'incrément qui le concerne.
- La documentation `/api` a été lue dans sa version publiée (Gethe/wow-ui-source), pas dans le client du joueur.

## Sources

- [Source d'interface du client Forever](https://github.com/Gethe/wow-ui-source/tree/forever), étiquettes 1.60.1 et 1.60.2
- [forever-addon-kit](https://github.com/Thunderz96/forever-addon-kit) (MIT)
- [GatherLite, procédure d'import](https://github.com/Wuild/GatherLite/blob/master/tools/wowhead/README.md)
- [pfQuest](https://github.com/shagu/pfQuest)
- [PTR 1.60.2](https://eu.forums.blizzard.com/en/wow/t/the-wow-forever-patch-1602-public-test-realm/651478)
- [Correctif SavedVariables signalé](https://lazygrip.net/guide/wow-forever)
- [Obscurcissement des GUID et royaumes](https://wowsod.pro/articles/wow-forever-layer-swap-addons-disabled-guid-realm-id-hotfix)
- [Vendeur du marché noir](https://www.wowhead.com/forever/news/new-black-market-vendor-caps-prices-on-high-end-reagents-383052)
- [Commission et dépôt HV](https://foreverbriefing.com/guides/wow-forever-auction-house)
- [Données HV officielles non exposées](https://github.com/jkc-be/goldbook/issues/67)

Les sites cités hors GitHub ont été vus par extraits de recherche, pas lus en entier.

# FarmPilot

Assistant de pilotage économique pour WoW Forever. Add-on gratuit, sans dépendance.

**État : incrément 0, cadrage.** Seul l'outil de diagnostic `FarmPilotProbe` existe. FarmPilot lui-même n'est pas développé.

| Document | Contenu |
|---|---|
| [Conception fonctionnelle](docs/02_CONCEPTION_FONCTIONNELLE.md) | À valider avant tout code. Décisions en section 10 |
| [Restrictions du client](docs/01_RESTRICTIONS_CLIENT.md) | Étude du client et prévisions H1 à H32 |
| [Tests du Probe](docs/03_TESTS_PROBE.md) | Installation et 26 tests en jeu |

## Développement

```
luacheck .
lua5.1 tests/probe_test.lua
tools/package.sh
```

`tools/package.sh` produit `dist/FarmPilotProbe-<version>.zip`. Une étiquette `v*` publie une release avec cette archive.

Licence : [MIT](LICENSE).

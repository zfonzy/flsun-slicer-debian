# FLSun T1 Max Slicer

Profils FlsunSlicer et configuration Klipper de la FLSUN T1 Max, alignés sur le plafond officiel de la machine : **1000 mm/s** et **30 000 mm/s²**. Les vitesses de coin restent à **5**, comme `square_corner_velocity` dans `printer.cfg`.

Le paquet installe les fichiers dans `/usr/share/flsun-t1-max-slicer/`. Il ne les copie pas tout seul dans le dossier de FlsunSlicer ni sur l'imprimante.

## Fichiers

| Fichier | Rôle |
|---|---|
| `profils/impression/FLSUN T1 Max.ini` | Vitesses, accélérations, coins |
| `profils/machine/FLSUN T1 Max.ini` | Plateau, buse, G-code de démarrage et de fin |
| `klipper/printer.cfg` | Config Klipper avec le drapeau de reprise et le nettoyage de position |

## Vitesses du profil d'impression

Valeurs en mm/s. Les accélérations du profil restent sous 30 000 mm/s² (la plus haute laissée en place est 13 000).

| Réglage | Valeur | Rôle |
|---|---:|---|
| Contour externe | 300 | Paroi visible |
| Périmètres | 400 | Parois internes |
| Remplissage | 700 | Remplissage interne |
| Remplissage plein | 400 | Zones pleines |
| Dessus | 300 | Dernières couches pleines |
| Première couche | 80 | Accroche sur le plateau |
| Déplacement | 1000 | Déplacements sans extrusion |
| Ponts | 80 | Portées dans le vide |
| Plafond | 1000 | Aucune vitesse du profil ne dépasse ce cap |
| Tous les coins | 5 | Contour, périmètres, remplissage, plein, dessus, ponts |

`square_corner_velocity` de Klipper vaut 5. FlsunSlicer écrit cette valeur avec `M205 X`. Une valeur de 150, 300 ou 800 remplace le 5 de l'imprimante pendant l'impression et rend les virages trop brusques. Ici, chaque coin du profil est à 5, donc le G-code émet `M205 X5`.

`M600` dans le profil machine appelle la macro `PAUSE`.

## Arrêt d'urgence et pause

Le bouton rouge de Mainsail n'envoie pas une macro. Il appelle `printer.emergency_stop`. Klipper éteint alors la carte (`Shutdown due to webhooks request`) et oublie le homing. C'est voulu : après cette coupure, la position des moteurs n'est plus fiable. `SAVE_GCODE_STATE` ne survit pas à cet arrêt.

La **Pause** est l'autre chemin. La macro `PAUSE` lève la buse, la gare, garde le homing et le fichier en cours. **Reprendre** continue dans la même session. `M600` fait la même chose, parce qu'il appelle `PAUSE`.

Ce que l'arrêt d'urgence n'efface pas : le module `locate_printing_gcode` a déjà noté, sur le disque de l'imprimante, le nom du fichier, l'octet (`file_position`), et X, Y, Z. Au moment d'une coupure, ces valeurs sont dans `savedVariables`.

Ce qui bloquait la reprise : deux secondes après chaque démarrage, la macro `LOAD_GCODE_OFFSETS` faisait `SAVE_VARIABLE VARIABLE=plr_flag VALUE=False`. Le drapeau `plr_flag` est celui que la reprise FLSUN consulte. Il était donc toujours faux, même quand une impression avait été coupée.

Correction dans `printer.cfg` :

- `START_PRINT` met `plr_flag` à vrai après le homing.
- `LOAD_GCODE_OFFSETS` le laisse à vrai s'il reste une impression interrompue (`was_interrupted` et `file_position` supérieur à 0). Sinon, il le remet à faux.
- `END_PRINT` et `CANCEL_PRINT` le remettent à faux.

Limite qui reste : le bouton rouge éteint encore la carte. Le homing est perdu. Une reprise doit refaire le zéro. Une coupure électrique du MCU ne rend pas la position des moteurs, seulement le dernier enregistrement disque (fichier, octet, X, Y, Z). La Pause reste le seul arrêt qui garde le homing sans redémarrer.

## Nettoyage du journal de position

Le journal qui survit à l'extinction de la carte est l'enregistrement `save_variables` : `file_position`, `x_pos`, `y_pos`, `z_pos`, `e_pos`. Il est réécrit quand ces variables changent, et encore au moment de l'arrêt.

La macro `CLEAR_PRINT_STATE` remet ces cinq valeurs à zéro. `END_PRINT` l'appelle après une impression menée à son terme. `CANCEL_PRINT` ne l'appelle pas : octet et position restent sur le disque.

Il n'y a pas de fichier journal qui grossit à chaque ligne de G-code. Entre deux écritures de `save_variables`, les derniers mouvements peuvent donc manquer à l'enregistrement. La copie fiable est celle écrite à l'arrêt.

Ce nettoyage est dans le fichier `printer.cfg` livré ici. Il est pris en compte au prochain démarrage de Klipper.

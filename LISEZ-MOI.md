# Installer les 157 véhicules réels (guide simple)

## Avant de commencer
- GTA VI version **1.0.2.1**, lancé avec **VODKA** (0.4.12 ou plus récent).
- **8 Go libres** pendant l'installation (3,7 Go ensuite).
- **[VISE](https://github.com/letilav0/VISE)** : **obligatoire**. Version 1.0.1 ou plus récente conseillée (0.9.8 minimum), avec `vise-menu.asi` activé. Sans VISE, `install.bat` s'arrête sans rien modifier.
- Le **menu NS VI** est **obligatoire** : c'est lui qui donne accès aux voitures. `install.bat` l'installe tout seul.
- Ferme le jeu. Le launcher Vodka peut rester ouvert.

## Installation
1. Clic droit sur le ZIP → **Extraire tout**. Ne lance rien depuis l'intérieur du ZIP.
2. Double-clique sur **`install.bat`**.
3. Il trouve tout seul ton dossier GTA VI et ton dossier VODKA. Vérifie que ce sont les bons, puis appuie sur **Entrée** à chaque question.
4. Attends **TERMINÉ !**, puis lance le jeu avec Vodka.

Tu n'as **aucun fichier à placer à la main** dans le dossier VODKA. Si le téléchargement coupe, relance `install.bat` : il reprend où il s'est arrêté.

## Faire apparaître une voiture
1. Charge ta partie Histoire, puis appuie sur **F12** pour ouvrir le menu NS VI.
2. Va dans **Véhicules > Spawn Véhicule > Véhicules réels** et choisis une catégorie.
3. Choisis une voiture par son vrai nom, puis **Entrée**. Gauche et droite changent de variante.
4. Plus rapide : la recherche en haut de la page trouve une voiture par son vrai nom.

Les voitures apparaissent aussi dans la circulation.

Tu as déjà le menu NS VI ? Tes réglages, ton garage et tes favoris sont gardés, et une version plus récente du menu est conservée.

## Problèmes fréquents

| Problème | Solution |
|---|---|
| VISE ne marche plus depuis une ancienne version du pack | Relance ce nouvel `install.bat` : il remet le fichier de VISE. S'il te le demande, relance ensuite `Install-VISE.cmd`. |
| F12 n'ouvre rien | Vérifie que VISE est installé et que `vise-menu.asi` est activé. Avec la génération d'images, il faut VISE 1.0.1 ou plus et `frame_gen_compat = safe` sous `[vise]` dans `vise.ini`. |
| La page « Véhicules réels » n'est pas dans le menu | Relance `install.bat`, et vérifie que le pack n'est pas désactivé (`toggle.bat`). |
| Je vois encore les voitures d'origine | Dans le launcher Vodka, page **Mods**, active **Native mods** et vérifie que `opensix_lite.dll` est activé. Puis relance `install.bat`. |
| Toujours les voitures d'origine | Regarde `opensix-mods.log` : il doit contenir `Lite: active`. S'il contient `validation failed`, ton jeu n'est pas en 1.0.2.1 ou `levels.rpf` a été modifié. |
| Voitures floues ou pièces absentes de loin | Monte **Vehicle HD Count** à **8** dans les réglages de Vodka. |
| J'ai deux dossiers VODKA | Choisis celui que ton launcher utilise : il est proposé en premier. |

## Désactiver ou désinstaller
- **`toggle.bat`** : désactive ou réactive les voitures.
- **`uninstall.bat`** : enlève le pack, sans toucher à tes autres mods. Le menu NS VI reste, sans sa page « Véhicules réels ».

## Nouveau dans la 1.1.0
- Portes de `emerus`, `furia`, `vitello` et `schutzen` : elles s'ouvrent comme sur la voiture d'origine du jeu (vers le haut pour `vitello`, sur le côté pour les trois autres) au lieu de rentrer dans la carrosserie.
- Pièces mal accrochées au moteur, à une aile, à la calandre ou au pare-chocs : rattachées au châssis (25 véhicules).
- Morceaux qui disparaissent ou buguent quand on monte dans la voiture : la liste des pièces de chaque morceau a été corrigée sur toutes les voitures (vu en jeu sur l'Audi RS3).
- Panneaux, portières ou vitres qui disparaissent ou se déplacent quand on monte, qu'on descend ou après un choc : il manquait dans presque tous les modèles la table qui dit à quelle pièce appartient chaque morceau. Elle est maintenant écrite pour toutes les voitures. Vérifié dans les fichiers, pas encore en jeu.
- Portières, capot, coffre et sièges avant qui se décalent quand on monte, qu'on roule ou après un choc : le jeu les replace là où ils sont sur sa voiture d'origine, alors que le pack les avait déplacés (jusqu'à plusieurs dizaines de centimètres). Leurs articulations sont maintenant là où le jeu les attend, sans changer la carrosserie. Mesuré en jeu, correction vérifiée dans les fichiers, pas encore en jeu.
- Calandre, bas de pare-chocs, passages de roues ou garnitures qui disparaissent quand on monte : ces morceaux étaient rattachés à une pièce que le jeu cache quand le joueur est à l'intérieur. Ils sont maintenant rattachés à la carrosserie. Corrigé dans les fichiers, pas encore vérifié en jeu.
- `cypher` (BMW M3 CS G80) : l'intérieur manquait dès que le jeu affichait le modèle simplifié. Il a été ajouté. Corrigé dans les fichiers, pas encore vérifié en jeu.
- Phare ou feu qui flottait à côté de certaines voitures verrouillées (Audi RS7 `animus` et 13 autres modèles) : ces feux étaient accrochés aux rétroviseurs et partaient avec eux quand le jeu les replie. Ils sont maintenant fixés à la voiture. Deux petites vitres accrochées à la mauvaise porte (`neon`, `astron`) sont aussi corrigées. Vérifié dans les fichiers, pas encore en jeu.
- Après un gros choc, la voiture est remise en forme au bout d'une seconde ; le réservoir et les pneus crevés gardent leur état. Chaque accident abîme le moteur (5 % pour un choc moyen, 12 % pour un gros) et il finit par casser.
- Vitres des voitures du pack : elles ne cassent plus quand on descend. En roulant, une vitre cassée ou une pièce détachée est réparée tout de suite ; le moteur, les pneus et la saleté gardent leur état.
- Vitres cassées : elles suivent maintenant la forme de la vraie voiture, au lieu de laisser un panneau noir (143 voitures). Vérifié dans les fichiers, pas encore en jeu.
- Les 157 véhicules du pack ne s'abîment plus à l'image après un choc (bosses, rayures, pièces détachées, phares, roues). Le moteur peut toujours casser, la conduite ne change pas et la saleté reste. Les autres véhicules du jeu ne changent pas. Il faut VISE. Pas encore vérifié en jeu.
- Corps de la `sanchez` (Yamaha YZ450F) trop petit : corrigé.
- Le menu **NS VI Mods** est maintenant obligatoire. Il est fourni, avec une page « Véhicules réels » qui liste les 157 voitures sous leur vrai nom.
- L'installation ne remplace plus le fichier de VISE.

## Licence
Ce pack est gratuit, mais il n'est **pas open source**. Le pack d'origine (1.0.0) a été créé par **[Politohh](https://github.com/Politohh/gta6-real-vehicles-pack)** ; la 1.1.0 est une version modifiée par NS VI Mods. Ce que NS VI Mods a ajouté (son menu, et ses scripts, corrections et textes de la 1.1.0) est protégé par la [licence NS VI Mods](LICENSE.txt) : interdit de le remettre en ligne, de le vendre ou de le reprendre dans un autre pack sans accord écrit.

Le pack d'origine de Politohh, les modèles de voitures et les outils des autres ne sont pas concernés : ils restent à leurs auteurs.

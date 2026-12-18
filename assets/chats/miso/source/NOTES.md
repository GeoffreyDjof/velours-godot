# Velours 3D · Miso et Ronce

**6 840 triangles, 33 os et 17 animations par chat.** Les deux GLB utilisent le même gabarit et les mêmes courbes. Pour Godot 4.8, copier chaque GLB **avec son fichier `.glb.import`** avant le premier import. Ces réglages préservent les appuis à 60 images/s et activent les 12 boucles.

[Comparaison à la même échelle avec Vuena](renders/comparison.png) · [Quatre passes de silhouette](renders/iterations.png) · [Licence CC0](../LICENSE.txt)

## Modèle

- Le dessin est en centimètres avec l'axe longitudinal dirigé vers le nez. Le GLB est en mètres, sol à Y = 0, nez vers +Z comme Vuena. À l'image 0 de `idle`, le maillage de Miso réimporté mesure **34,00 cm au garrot** et **46,01 cm en projection horizontale** entre le nez et le pivot de `Tail01`. Le crâne et le museau occupent environ 10,7 cm. La chaîne de queue mesure 6 × 4,7 cm, soit 28,2 cm au repos.
- Le tronc est construit par sections asymétriques, avec un creux entre croupe et garrot, un bas-ventre plus ample et des sections obliques au cou. Les volumes des membres se recouvrent sous le pelage. Les yeux en amande, les pavillons creux, les moustaches, le menton articulé et la cavité buccale sont géométriques.
- Un seul maillage `cat_LOD0`, une surface et un matériau mat par robe, rugosité 0,92. Les couleurs par coin de face deviennent `COLOR_0` dans le GLB. Les contours des rayures suivent les anneaux du maillage. Miso a les yeux verts et les pieds crème. Ronce a les yeux ambrés, une robe ardoise et le bout de queue crème.
- Le squelette comprend `Root`, `Pelvis`, `Spine01…03`, `Neck`, `Head`, `Jaw`, `Lids`, `Ear.L`, `Ear.R`, quatre chaînes de quatre os et `Tail01…06`. Les oreilles peuvent être orientées séparément après lecture de la pose. Le contrôleur du jeu garde la responsabilité d'associer une oreille et la tête à la position d'un bruit.
- Les poids sont calculés automatiquement par interpolation le long des sections, avec corrections locales autour des articulations. Chaque sommet dépend d'un ou deux os. Cette pondération procédurale évite de transférer l'influence d'une patte à sa voisine. L'IK analytique fixe le pied, oriente le carpe ou le métatarse, puis résout le triangle de l'épaule au poignet ou de la hanche au jarret. Les rotations locales sont échantillonnées avant export. Aucun contrôleur IK à installer en jeu.

## Cadence et clips

`Root` reste fixe. Le jeu porte la translation et la trajectoire du saut. Pour les quatre allures, multiplier la cadence par **vitesse réelle / vitesse de référence**, avec les deux vitesses dans la même direction de déplacement. Au repos ou pendant un geste ponctuel, lire le clip à sa cadence native.

| Planche | Durée (s) | Référence (m/s) | Lecture et mouvement |
|---|---:|---:|---|
| [walk](renders/walk.png) | 0,2667 | 2,00 | Boucle de 53,3 cm. Chaque antérieur suit le postérieur du même côté de 19 % du cycle. |
| [run](renders/run.png) | 0,30 | 6,00 | Boucle de 1,80 m. Galop rotatoire, postérieur gauche, postérieur droit, antérieur droit, antérieur gauche. Deux suspensions. |
| [stalk](renders/stalk.png) | 0,50 | 0,80 | Boucle de 40 cm. Appuis plus longs, épaules mobiles et ventre abaissé. |
| [climb](renders/climb.png) | 0,60 | 0,65 | Boucle de 39 cm le long du tronc incliné à 54° au-dessus de l'horizontale. La pente est déjà dans la pose. |
| `idle` | 3,50 | 0 | Boucle. Respiration, écoute, clignement et queue en crochet. |
| `idle_alt` | 2,50 | 0 | Boucle. Regard latéral et queue basse. |
| `pounce_ready` | 0,90 | 0 | Boucle. Deux ondulations du bassin et cinq frémissements de la queue. |
| `sit` | 2,80 | 0 | Boucle assise. |
| `lie` | 2,40 | 0 | Boucle couchée, antérieurs allongés. |
| [sleep](renders/sleep.png) | 3,60 | 0 | Boucle enroulée, yeux fermés, queue sur le nez. |
| `groom` | 1,80 | 0 | Boucle de trois mouvements de toilette sur la patte avant gauche. |
| `eat` | 1,40 | 0 | Boucle. Museau abaissé, mastication. |
| `jump` | 0,90 | 0 | Une fois. Flexion à 17 %, poussée vers 35 %, allongement vers 54 %, amorti vers 81 %. |
| `attack` | 0,60 | 0 | Une fois. Bond court, antérieurs plus écartés. |
| `call` | 1,10 | 0 | Une fois. Relèvement de tête et ouverture de la mâchoire. |
| `hit` | 0,60 | 0 | Une fois. Recul puis reprise d'appui. |
| `death` | 1,40 | 0 | Une fois. Affaissement et maintien au sol. |

Les douze noms de Vuena sont repris à l'identique. Les ajouts sont `stalk`, `pounce_ready`, `lie`, `groom` et `climb`. Les os, les durées et les événements de gameplay ne sont pas un contrat de compatibilité avec Vuena. Aucun son ni événement de contact n'est inclus.

## Reproduire les exports et planches

Se placer dans `assets/chats/miso/source/`. Blender 5.3.1 fournit Python, NumPy et l’extension glTF. Les deux premières commandes réécrivent les modèles dans le dossier parent.

```sh
blender -b --factory-startup --python-exit-code 1 -P generate_cat.py -- --coat=miso --out=../miso.glb
blender -b --factory-startup --python-exit-code 1 -P generate_cat.py -- --coat=ronce --out=../ronce.glb
blender -b --factory-startup --python-exit-code 1 -P render_sheets.py -- \
  --assets .. --out renders --vuena ../../vuena/vuena.glb
```

Seule la comparaison lit ce modèle. Pour refaire un sous-ensemble sans Vuena, ajouter par exemple `--only walk run`. Le script réimporte les GLB, évalue les poses et rend avec Workbench en projection orthographique. Chaque colonne associe le même instant de profil et de trois quarts. Le sommeil est vu de plus haut pour montrer le contact de la queue. La ligne sous le profil matérialise l'appui. Les six instants évitent de doubler la première pose, sauf pour `death` qui montre son état final.

La comparaison conserve les unités natives et une caméra commune. Workbench utilise les couleurs de sommets pour toute la scène. L'albédo UV de Vuena est donc échantillonné sur une copie de rendu subdivisée sans lissage. Les lignes du pelage de référence peuvent perdre en précision.

## Évolution de la silhouette

La [planche des quatre silhouettes](renders/iterations.png) montre les changements de posture au fil des réglages.

| Passe | Triangles | Observation et intervention |
|---|---:|---|
| 01 | 6 682 | Le profil montrait deux pattes superposées, un dos très creusé au galop et un vide entre le nez et la queue. Au galop les doigts descendaient de 2,6 mm sous le sol. La tête traversait le sol à la fin de `death`. |
| 02 | 6 994 | Décalage des appuis au repos, coude avancé, doigts arrondis, recul limité au retour des membres, flexion du dos réduite. Correction du contact au sol et rapprochement de la queue. Le coude dépassait encore du chat endormi. La mâchoire ouverte paraissait détachée de près. |
| 03 | 6 792 | Repli du coude droit et des postérieurs, nouveau chanfrein, menton prolongé, intérieur de bouche déformable, yeux fermés en sommeil. Ajout des repères d'appui. Le profil assis montrait encore un pli de poitrail et la queue partait trop brusquement de la croupe. |
| 04 | 6 840 | Déformation des rayures limitée aux flancs, poids corrigés sous la gorge, deux anneaux de raccord à la base de la queue. Courbe resserrée sur le museau. Mastication et frémissement visibles entre les six instants. |

## Vérification Godot 4.8

Pour isoler les réglages d’import, copier les deux chats et leurs préréglages dans un projet temporaire.

```sh
mkdir -p .work
project=$(mktemp -d "$PWD/.work/godot.XXXXXX")
cp ../miso.glb ../ronce.glb ../miso.glb.import ../ronce.glb.import list_animations.gd "$project/"
(
  cd "$project" || exit 1
  printf 'config_version=5\n[application]\nconfig/name="Miso QA"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n' > project.godot
  godot --headless --import &&
  godot --headless --script list_animations.gd
)
```

Le script instancie les deux scènes, liste les animations, vérifie le squelette, la couleur, le nombre de triangles et les modes de lecture. Il échantillonne les transformations des os à 60 Hz. Il compare la première et la dernière pose, contrôle la racine et mesure le recul des pivots de patte à hauteur d'appui.

- Sans les préréglages, l'import par défaut à 30 images/s avec optimisation des pistes a déplacé le pivot d'un pied de 24,5 mm en hauteur pendant un appui du galop. Il laissait aussi les clips en lecture simple. Les fichiers fournis règlent `animation/fps=60`, désactivent `optimizer/enabled` sur `AnimationPlayer` et définissent les boucles par nom.

## Limites à garder en tête

La marche à 2 m/s est une marche très rapide sur ce gabarit. Les épaules et les cuisses sont des volumes imbriqués. En gros plan, certains plis restent anguleux, surtout sur le flanc extérieur du chat enroulé. Le contact de la queue et du nez est posé à la main et peut se perdre pendant une transition. Les moustaches et les mouvements de mâchoire deviennent discrets à distance.

Les clips assis et couchés sont des poses vivantes, sans transition d'entrée dédiée. La grimpe vise une pente fixe et le saut dépend du déplacement physique du personnage. Le test headless couvre les scènes et les pistes importées. Il ne valide ni le mélange dans l'AnimationTree du jeu, ni les prises du poirier, ni la lisibilité à 13 m de nuit.

# La famille de Miso et le renard

Les huit scènes héritent chacune de leur GLB. Elles s’instancient sans script de jeu.
Le [générateur de Miso](../../assets/chats/miso/source/generate_cat.py) dessine en
centimètres puis exporte en mètres, nez vers +Z, sol à Y = 0. Le squelette garde
les 33 noms, l’ordre et la parenté des os de Miso. Les longueurs au repos
dépendent du gabarit. Utiliser les animations embarquées avec chaque modèle.

| Scène | Garrot | Triangles | Clips | Robe et gestes |
|---|---:|---:|---:|---|
| [Chaton](../../assets/chats/chaton/Chaton.tscn) | 12 cm | 2 952 | 21 | Miso roux, `crawl`, `knead`, `suckle`, `play_pounce` |
| [Frere](../../assets/chats/frere/Frere.tscn) | 12 cm | 2 952 | 21 | Cendré, mêmes gestes |
| [Soeur](../../assets/chats/soeur/Soeur.tscn) | 12 cm | 2 952 | 21 | Crème, mêmes gestes |
| [Jeune](../../assets/chats/jeune/Jeune.tscn) | 25 cm | 8 296 | 17 | Miso au premier printemps |
| [Vieux](../../assets/chats/vieux/Vieux.tscn) | 34 cm | 8 296 | 18 | Museau gris, marche courte, `knead` pour le dernier pétrissage |
| [Mere](../../assets/chats/mere/Mere.tscn) | 34 cm | 8 988 | 20 | Tigrée brune, `paw_raised`, `carry_mouse`, `lie_nursing` |
| [Matou](../../assets/chats/matou/Matou.tscn) | 34 cm | 8 412 | 18 | Noir et blanc, oreille gauche entaillée, `threat` |
| [Renard](../../assets/faune/renard/Renard.tscn) | 40 cm | 8 086 | 6 | `idle`, `walk`, `trot`, `sniff`, `pounce`, `flee` |

## Générer

Depuis la racine du dépôt, avec Blender 5.3.1, Python 3 et Godot 4.8 dans le PATH.

```sh
python3 tools/blender/famille.py
godot --headless --import
godot --headless --script res://qa/run.gd
```

Pour isoler deux modèles, lancer `python3 tools/blender/famille.py mere renard`.
Godot complète les fichiers d’import au premier passage. Conserver les UID,
l’échantillonnage à 60 Hz, les boucles et la désactivation de l’optimiseur.
Les couleurs par sommet et le matériau mat n’utilisent ni texture ni tangentes.

Les huit modèles ont des normales lissées. Le seuil des arêtes vives est de 50°,
porté à 55° chez les petits pour arrondir les pattes et la queue à sept côtés.
Les trois chatons gardent leur maillage sous 3 000 triangles. Sur les cinq autres
modèles, une subdivision transversale double les segments autour du crâne
et du dos jusqu’au bout des rayures. Le plafond reste strictement inférieur à
9 000 triangles. Le profil `adulte` de Miso et Ronce conserve son rendu d’origine.

Chez la mère, le brun-gris du dos s’éclaircit sur les flancs jusqu’au ventre crème.
Les anneaux brun foncé se détachent sur un fond beige qui s’éclaircit vers
la pointe sombre. Chaque face garde ses propres couleurs aux coins pour
préserver le contour des rayures pendant le lissage.

### Croissance et robes

`--age` interpole les proportions et la hauteur au garrot (12 + 22 × âge, en cm)
à la génération. Les extrêmes sont le chaton à 0 et l’adulte à 1. Le profil
`jeune` vaut 13/22. Le profil `chaton` conserve le maillage allégé et les gestes
du nid. Le crâne, la base des oreilles, les coussinets et la queue évoluent
séparément. `--coat` pilote les couleurs. Les petits utilisent `miso`, `cendre`
et `creme`. Exemple pour un jeune cendré de 23 cm au garrot.

```sh
blender -b --factory-startup --python-exit-code 1 \
  -P assets/chats/miso/source/generate_cat.py -- \
  --profile=jeune --age=0.5 --coat=cendre --out=build/jeune-cendre.glb
```

## Lire les gestes

- La racine reste fixe. Le jeu assure les trajectoires, y compris pour les bonds.
  Les 17 clips de Miso sont présents sur chaque chat. Les nouveaux bonds
  `play_pounce` et `pounce` se jouent une fois. Les autres ajouts bouclent.
- `walk` dure 36 images pour le vieux Miso contre 16 pour Miso adulte.
  Les pas plus courts, le bassin moins mobile et le port de tête bas sont dans le clip.
- La souris de `carry_mouse` est un accessoire visuel intégré à la tête.
  La forme `Souris` se replie dans le museau hors de ce clip. Éviter de montrer
  simultanément une autre proie au niveau de la gueule. Le jeu reste responsable
  de la souris vivante après le lâcher. Le matou déploie la forme `Echine` pour
  hérisser son dos. Aucun os supplémentaire n’est nécessaire.
- Vitesses d’appui natives à cadence 1 pour le renard, en m/s, à partir de la
  longueur du pas et de la durée du cycle. Marche 1,67, trot 3,22 et fuite 8,12.
  La marche de la mère avec la souris vaut 0,99 m/s et celle du vieux Miso 0,57 m/s.
  Pour les allures héritées des jeunes, multiplier les vitesses de référence de
  [Miso](../../assets/chats/miso/source/NOTES.md) par le rapport garrot / 34 cm.

## Examiner les captures

Ouvrir [Planche.tscn](tests/Planche.tscn) pour observer le nid animé.
Pour enregistrer les vues sur le terrain du jeu avec sa lumière de jour et de nuit,
lancer dans une session graphique la commande suivante.

```sh
godot --windowed --fixed-fps 60 res://tools/blender/tests/Planche.tscn -- \
  --seed=1234 --out=res://build/famille
```

Les 30 vues et les deux planches `planche.png` et `gestes.png` font 1 920 × 1 080.
Les images 08 et 09 montrent la mère à 15 m avec le champ vertical de 54° du jeu.
Seule la vignette sur la planche agrandit la zone centrale. L’image 11 réunit Miso
et sa mère sous la même lumière. Les vues 02 et 07 gardent Miso à gauche pour
comparer le lissage du chaton et du matou à droite. La paille au seuil de
la grange est un décor d’essai. Elle reste dans le banc de capture.

Le [test](tests/test_famille.gd) instancie les huit scènes, compare le squelette
à Miso, mesure le garrot sur le maillage au repos et vérifie les clips à 60 Hz.
Il vérifie le budget de triangles, le lissage et les démarcations de couleur.
Il contrôle aussi les yeux fermés, la patte levée, l’alternance du pétrissage
et le retour au repos des formes animées. Les scènes et scripts de ces huit modèles sont sous CC0.

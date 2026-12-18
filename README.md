# Velours 3D

Je suis Miso. Je suis né dans la paille de la grange de Lucien. Au début, je suis la queue rayée de ma mère entre les planches. Un printemps plus tard, la nuit me surprend derrière la haie. Où vais-je dormir seul ?

Trois ans. Ronce vient d’arriver de Paris dans un carton. Je sais maintenant où passer. Si je lui montre le chemin du lit de Lucien, demain je l’y trouverai peut-être.

Treize ans. L’herbe a gardé la trace de mes pas. Ce soir, je choisis où me coucher.

![Miso perché sur un arbre de la ferme au couchant](docs/miso.jpg)

## Jouer

Avec **Godot 4.8 stable**, importe `project.godot` et appuie sur **F5**. Depuis un terminal, place-toi à la racine du projet et lance ces deux commandes.

```sh
godot --headless --import
godot --windowed
```

Choisis **Une vie** pour naître au Nid. Le menu indique la graine de la ferme. **Changer de graine** accepte un entier, y compris zéro. Laisse le champ vide pour en tirer un autre. Après une première vie, **Reprendre à l’âge…** permet de tester un âge en repartant sans acquis.

Une vie dure environ 85 minutes. Tu peux prendre ton temps pour rentrer ou prolonger la vieillesse aussi longtemps que tu le souhaites.

| Âge | Que faire |
|---|---|
| Nid | Avancer vers la chaleur avec Z ou W, dévier avec Q et D. Miso rejoint sa mère même si tu le laisses ramper seul. |
| Chaton | Suivre la queue rayée de la mère pendant une journée de 12 minutes. Passer sous la porte basse de la grange. Après cinq minutes et deux gestes distincts observés, maintenir **E** au nid pour dormir plus tôt. |
| Jeune | Au second crépuscule, traverser la haie. De nuit, maintenir **E** pendant 1,5 s au couchage choisi. Les quatre foyers sont la paille de la grange, le grenier, le lit de Lucien et l’abri du verger. Pour retourner dans la grange, sauter par la lucarne. |
| Adulte | Partir de la cour vers la crête et explorer pendant trois journées. À partir de la minute 32, l’invite au pied de Miso rappelle de maintenir **E** pour dormir. |
| Vieux | Revenir au foyer choisi. Ronce dort sur le lit de Lucien si elle le connaît, sinon à côté. À l’arrêt, **E** permet de se coucher. Bouger pour se relever. Après dix minutes, relâcher **E** et laisser « Dernier sommeil » affiché une seconde avant de confirmer avec **E**. |

Après les souvenirs, **Une autre vie** ramène au Nid sur la même ferme. Les planches couchées et les chemins usés restent pendant la session. Le nouveau chaton réapprend les gestes et les rencontres. **Changer de graine** crée une ferme neuve.

## Commandes

Appuie sur **Échap** pour libérer la souris. Les flèches permettent de diriger le regard et de jouer entièrement au clavier.

| Commande | Geste |
|---|---|
| ZQSD ou WASD | Marcher dans la direction de la caméra |
| ← et → | Tourner la caméra |
| ↑ et ↓ | Lever ou baisser le regard |
| Maj | Courir. Après épuisement, marcher ou rester immobile 3 s, même tapi ou perché |
| C ou Ctrl | Se tapir pour approcher une souris |
| Espace | Maintenir pour charger le bond, puis relâcher pour sauter. En traque, viser une proie |
| E | Attraper une proie au contact des pattes, la lâcher, pousser la planche ou manger à la gamelle |
| M | Miauler près du lit de Lucien ou appeler Ronce |
| E maintenu 1,5 s | Dormir au nid, choisir un foyer ou finir l’âge Adulte. Rester à l’arrêt, les pattes libres, loin des objets à utiliser |
| F1 | Afficher ou masquer l’aide et rappeler les gestes déjà appris |
| Échap, puis clic | Libérer la souris, puis la recapturer pour piloter la caméra |
| ⌘Q sur macOS | Quitter |

Le [guide des commandes](ui/README.md) détaille les signes qui annoncent un bond court ou un bond long.

Sous l’auvent de la maison, Lucien fait la sieste sur son lit de camp. Miauler près du lit lui fait ouvrir un œil. Monter sur le matelas et insister peut valoir une caresse à Miso… ou faire voler une pantoufle.

Ronce, la chatte ardoise au bout de la queue crème, chasse quand elle est tapie. Rester calme tout près d’elle pendant quatre secondes pour qu’elle s’assoie. Elle répond alors au miaulement de Miso. Rentrer à pied avec elle par une brèche pour lui montrer le lit.

## Retrouver la même ferme

La graine détermine le relief de la ferme et les rencontres. Pour commencer directement à l’âge adulte dans la ferme 1234, lance le jeu avec les deux options suivantes.

```sh
godot --windowed -- --seed=1234 --age=adult
```

L’option `--age` accepte `nest`, `kitten`, `young`, `adult` et `old`. Elle saute le menu. Les âges suivants se jouent normalement.

## Vérifier le jeu

Après l’import, la première commande exécute la suite de tests. La seconde rejoue les cinq âges en accéléré sur une ferme déterminée.

```sh
godot --headless --fixed-fps 60 --script res://qa/run.gd
godot --headless --fixed-fps 60 --script res://game/tests/life_run.gd -- --seed=1234
```

Pour isoler une partie de la suite, ajoute `-- --group=cat`, `-- --group=autres` ou `-- --group=longs` à la première commande. Pour enregistrer les étapes de la vie dans `build/vie/`, remplace `--headless` par `--windowed --resolution 1920x1080 --disable-vsync` dans la seconde.

## Repères dans les sources

- Le [scénario](docs/SCENARIO.md) raconte la vie de Miso jusqu’à son dernier soir. Il dévoile la fin du jeu.
- [Les âges](game/ages.gd) et [la mémoire](progress/legacy.gd) relient les étapes d’une vie et les traces laissées dans la ferme.
- Les [modèles de la famille](tools/blender/README.md) et les [animations de Miso et Ronce](assets/chats/miso/source/NOTES.md) sont fournis avec leurs scripts Blender.

## Exporter

Installe les modèles d’export de Godot 4.8 stable. Les commandes suivantes produisent respectivement une archive locale pour macOS et une version Web. Pour tester cette dernière, ouvre [la page locale](http://127.0.0.1:8080/) après la troisième commande.

```sh
tools/export.sh macOS
tools/export.sh Web
python3 -m http.server 8080 --bind 127.0.0.1 --directory build/web
```

L’archive `build/macos/Velours.zip` utilise une signature locale. Elle n’est pas notariée.

## Crédits

Conception du jeu · **Geo Geo**

Les notices `LICENSE.txt` accompagnent les [modèles et les sons](assets/), dont [Miso et Ronce](assets/chats/miso/LICENSE.txt), [le modèle de comparaison de Vuena](assets/chats/vuena/LICENSE.txt) et [les sons de la ferme](assets/sons/). Les déclarations CC0 d’origine sont conservées.

Le projet utilise [Godot Engine](https://godotengine.org/license/). Pour distribuer un export, joins les [notices du moteur et de ses dépendances](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html).

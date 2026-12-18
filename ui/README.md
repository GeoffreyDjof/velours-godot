# Les commandes de Miso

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

**Pour sauter sur une fourche ou sur le lit de Lucien**, tourne Miso vers la cible et maintiens **Espace**. L’invite « Espace · sauter » indique qu’un bond court suffit. Si elle dit « Espace maintenu · sauter », garde la touche enfoncée jusqu’à ce que l’invite disparaisse, puis relâche.

- À **0,20 s**, le bout de la queue frémit. Le bond porte à **1,20 m** jusqu’à **0,30 s**. Une fois l’enchaînement appris, ce signal suffit aussi pour passer à la fourche suivante.
- Après **0,30 s**, la portée augmente progressivement. À **0,45 s**, Miso plaque les oreilles, sa queue frémit plus fort et il peut franchir **2,40 m**. Le chaton reste limité au bond court.

L’aide s’affiche pendant les 20 premières secondes. Les invites d’action disparaissent après trois réussites guidées. Le rappel du sommeil revient à chaque âge. Une souris en vue à moins de 6 m te montre quand te tapir. **F1** fait revenir les rappels dans leur contexte.

## Reproduire les captures

Après l’import, lance cette scène depuis la racine du dépôt avec Godot 4.8 dans une session graphique.

```sh
godot --windowed --resolution 1920x1080 --disable-vsync --fixed-fps 60 res://ui/tests/Captures.tscn -- --seed=1234
```

Les PNG vont dans `build/commandes/`. Compare les images 02 à 06 pour voir la queue frémir, puis la 07 pour les oreilles plaquées et le bassin abaissé. Les images 11 et 11b montrent les deux invites de saut devant la même fourche.

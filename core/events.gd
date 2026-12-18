extends Node

signal age_changed(age: StringName)
signal age_finished(age: StringName)
signal noise_emitted(pos: Vector3, radius: float, kind: StringName, source: Node)
signal passage_opened(id: StringName)
signal prey_caught(prey: Node)
signal prey_released(prey: Node, pos: Vector3)
signal skill_learned(id: StringName)
signal memory_recorded(id: StringName, data: Dictionary)

## Sous-titre sonore ou réplique, affiché uniquement par ui/ pendant la durée indiquée.
signal subtitle(text: String, source: Node, seconds: float)

## Le chat prend appui sur une prise du groupe climb_grip.
signal grip_reached(grip: Node3D, cat: Node)

## Le chat a mangé à la gamelle.
signal cat_fed(cat: Node)

## Lucien passe à asleep, stirring, eye_open, petting, startled, away ou window.
signal lucien_changed(state: StringName)

## Ronce passe à hunt (tapie), sit (assise, répond), follow, flee ou nap.
signal ronce_changed(state: StringName)

## Le joueur demande à dormir ici une fois le seuil de son âge atteint.
signal sleep_requested(cat: Node)

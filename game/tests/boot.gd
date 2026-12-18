extends Node
## Même ordre d'entrée des autoloads et de Main qu'au lancement sans --script.


func _ready() -> void:
	await get_tree().process_frame
	var main := get_parent()
	var cat := main.get_node("Cat")
	print("Départ · ", Life.age, " · ", cat.model_scene.resource_path, " · ", Seed.game_seed)
	main.notification(NOTIFICATION_WM_CLOSE_REQUEST)

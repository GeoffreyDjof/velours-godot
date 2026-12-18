extends Node

var game_seed: int = randi()


func _enter_tree() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="):
			var value := argument.trim_prefix("--seed=")
			if not value.is_valid_int():
				push_error("Graine entière attendue pour --seed.")
				get_tree().quit(1)
				return
			game_seed = value.to_int()
	print("Velours · graine ", game_seed)


## Conserver le générateur retourné pour poursuivre la séquence de cet individu.
func rng_for(system: StringName, id: StringName) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	var key := JSON.stringify([str(game_seed), String(system), String(id)])
	rng.seed = key.sha256_buffer().decode_s64(0)
	return rng

extends RefCounted


func test_event_signal_argument_counts() -> void:
	const EXPECTED := {
		&"age_changed": 1, &"noise_emitted": 4, &"passage_opened": 1, &"prey_caught": 1, &"prey_released": 2,
		&"skill_learned": 1, &"memory_recorded": 2, &"subtitle": 3, &"grip_reached": 2,
		&"cat_fed": 1, &"lucien_changed": 1, &"ronce_changed": 1, &"sleep_requested": 1,
	}
	var counts: Dictionary[StringName, int] = {}
	for info: Dictionary in Events.get_signal_list():
		counts[info.name] = info.args.size()
	for id: StringName in EXPECTED:
		assert(counts.has(id), "Signal absent · Events.%s" % id)
		assert(counts[id] == EXPECTED[id], "Events.%s · %d arguments attendus, %d reçus" % [
			id, EXPECTED[id], counts[id]])

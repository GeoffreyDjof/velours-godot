# Run inside the temporary project described in NOTES.md with Godot 4.8.
extends SceneTree

const CLIPS := [
    "attack", "call", "climb", "death", "eat", "groom", "hit", "idle", "idle_alt",
    "jump", "lie", "pounce_ready", "run", "sit", "sleep", "stalk", "walk"
]
const SPEEDS := {"walk": 2.0, "run": 6.0, "stalk": 0.8, "climb": 0.65}
const ONE_SHOTS := ["attack", "call", "death", "hit", "jump"]
const CONTACT_PAIRS := {"walk": 30, "run": 11, "stalk": 74, "climb": 84}
var errors := 0


func check(condition: bool, message: String) -> void:
    if not condition:
        push_error(message)
        errors += 1


func _initialize() -> void:
    run.call_deferred()


func run() -> void:
    for asset in ["miso", "ronce"]:
        var scene := load("res://%s.glb" % asset) as PackedScene
        check(scene != null, asset + " failed to import")
        if scene == null:
            continue
        var model := scene.instantiate()
        root.add_child(model)
        inspect(model, asset)
        model.free()
    print("errors=", errors)
    quit(1 if errors else 0)


func inspect(model: Node, asset: String) -> void:
    var players := model.find_children("*", "AnimationPlayer", true, false)
    var rigs := model.find_children("*", "Skeleton3D", true, false)
    var meshes := model.find_children("*", "MeshInstance3D", true, false)
    if players.size() != 1 or rigs.size() != 1 or meshes.size() != 1:
        check(false, asset + " missing player, mesh or skeleton")
        return
    var animator := players[0] as AnimationPlayer
    var rig := rigs[0] as Skeleton3D
    var mesh := (meshes[0] as MeshInstance3D).mesh
    var tri_count := mesh.get_faces().size() / 3
    var count := rig.get_bone_count()
    var clips := animator.get_animation_list()
    print(asset, "  triangles=", tri_count, "  bones=", count, "  clips=", clips.size(), "  ", clips)
    check(tri_count >= 3000 and tri_count <= 8000, "triangle budget")
    check(clips.size() == CLIPS.size(), "clip count")
    check(count == 33, "skeleton size")
    check(mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] != null, "missing coat")
    var material := mesh.surface_get_material(0) as BaseMaterial3D
    check(material != null and material.vertex_color_use_as_albedo, "missing colour binding")
    var root_id := rig.find_bone("Root")
    check(root_id >= 0, "Root missing")
    if root_id < 0:
        return
    for name in CLIPS:
        check(name in clips, "missing " + name)
        if name not in clips:
            continue
        var clip := animator.get_animation(name)
        var loop := Animation.LOOP_NONE if name in ONE_SHOTS else Animation.LOOP_LINEAR
        check(clip.loop_mode == loop, name + " loop mode (check .glb.import)")
        animator.play(name)
        var samples := roundi(clip.length * 60)
        var first: Array[Transform3D] = []
        var previous := {}
        var max_drift := 0.0
        var closure := 0.0
        var max_slip := 0.0
        var contacts := 0
        for i in range(samples + 1):
            animator.seek(i * clip.length / samples, true)
            max_drift = maxf(max_drift, rig.get_bone_global_pose(root_id).origin.length())
            if i == 0 or i == samples:
                for idx in count:
                    var pose := rig.get_bone_global_pose(idx)
                    if i == 0:
                        first.append(pose)
                    else:
                        closure = maxf(closure, pose.origin.distance_to(first[idx].origin))
                        for axis in 3:
                            closure = maxf(closure, pose.basis[axis].distance_to(first[idx].basis[axis]))
            if name in SPEEDS:
                for foot in ["Forepaw.L", "Forepaw.R", "Hindpaw.L", "Hindpaw.R"]:
                    var point := rig.get_bone_global_pose(rig.find_bone(foot)).origin
                    if name == "climb":
                        point = point.rotated(Vector3.RIGHT, deg_to_rad(54))
                    if absf(point.y - 0.0185) < 0.0001:
                        if foot in previous:
                            contacts += 1
                            var move: Vector3 = point - previous[foot]
                            max_slip = maxf(max_slip, (move + Vector3.BACK * SPEEDS[name] / 60.0).length())
                        previous[foot] = point
                    else:
                        previous.erase(foot)
        check(max_drift < 0.0001, name + " root drift")
        if name != "death":
            check(closure < 0.0005, name + " open cycle")
        if name in SPEEDS:
            check(contacts == CONTACT_PAIRS[name] and max_slip < 0.00001,
                    name + " foot drift (check .glb.import, 60 FPS and optimizer disabled)")
        print("  %-13s %.4fs  loop=%d  root=%.6f  closure=%.6f  contacts=%d  slip=%.3fmm" %
            [name, clip.length, clip.loop_mode, max_drift, closure, contacts, max_slip*1000])

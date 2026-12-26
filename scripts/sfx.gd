class_name Sfx
extends RefCounted

# Plays a sound from assets/sounds. With a position it gets quieter with distance.
static func play(node: Node, sound: String, at: Variant = null) -> void:
	if not node.is_inside_tree():
		return
	var player: Node
	if at == null:
		player = AudioStreamPlayer.new()
	else:
		player = AudioStreamPlayer2D.new()
		player.position = at
		player.max_distance = 1200.0
	player.stream = load("res://assets/sounds/%s.wav" % sound)
	player.volume_db = -6.0
	# Added to the root so the sound survives a scene change.
	player.finished.connect(player.queue_free)
	node.get_tree().root.add_child.call_deferred(player)
	player.ready.connect(player.play)

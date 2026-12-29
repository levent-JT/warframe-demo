extends RefCounted

enum Kind { HIT, HEAVY, HEADSHOT, KILL, HEADSHOT_KILL }
signal victim_hit(victim: TargetBot, kind: int, point: Vector3)
signal confirmed(killed: bool, is_headshot: bool)
signal strongest(kind: int)

var best := -1

func begin() -> void:
	best = -1

func record(victim: TargetBot, killed: bool, head: bool, heavy: bool, point: Vector3) -> void:
	var kind := Kind.HEAVY if heavy else Kind.HIT
	if head: kind = Kind.HEADSHOT
	if killed: kind = Kind.HEADSHOT_KILL if head else Kind.KILL
	best = maxi(best,kind)
	victim_hit.emit(victim,kind,point)

# One cue per discharge. Never combine different victims' flags.
func finish(audio: TacticalAudio) -> void:
	if best < 0: return
	var killed := best >= Kind.KILL
	var head := best == Kind.HEADSHOT or best == Kind.HEADSHOT_KILL
	if head: audio.play("headshot_dink",-2.0)
	audio.play("kill_hitmarker" if killed else "hitmarker",-4.0,0.82 if best == Kind.HEAVY else 1.0)
	strongest.emit(best)
	confirmed.emit(killed,head)

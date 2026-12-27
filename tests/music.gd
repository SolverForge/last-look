extends "res://tests/harness.gd"

func run() -> void:
	await fresh({})
	check(g.music.size() == 4, "menu and three heist scores")
	if not failed:
		g.volumes[0] = 0.5
		g.volumes[1] = 0.85
		g.apply_mix()
		for job in 3:
			g.job = job
			g.begin(false,1)
			await settle()
			for frame in 60: g.music_mix(DT)
			var player = g.music[job+1]
			check(player.playing and player.volume_db > -20, "job %d audible" % job)
			for other in g.music:
				if other != player: check(not other.playing, "other theme stopped")
			var level: float = player.volume_db
			g.stealth = false
			g.footfall()
			check(g.step_player.playing and g.step_player.volume_db > level,"running steps above score gain")
			g.chirp(1350,0.12)
			for frame in 5: g.music_mix(DT)
			check(g.audio.playing and player.volume_db < level - 2,"coin clears space in score")
			g.music_mix(1.0)
			check(absf(level - player.volume_db) < 0.1,"score returns after cue")
			g.key(KEY_ESCAPE)
			g.music_mix(1.0)
			check(player.playing and player.volume_db < level - 6, "pause keeps score under menu")
			g.choose(1)
			g.music_mix(1.0)
			check(g.status == "sound" and player.playing and player.volume_db < level - 6, "sound settings keep the paused room")
			g.choose(2)
			g.choose(3)
			g.music_mix(1.0)
			check(g.music[0].playing and not player.playing, "return to menu score")
		for i in g.music.size():
			var wav = g.music[i].stream
			check(wav.loop_end == wav.data.size()/4 and wav.loop_mode == AudioStreamWAV.LOOP_FORWARD,"full stereo loop")
			if OS.has_environment("LAST_LOOK_AUDITION"):
				check(wav.save_to_wav(OS.get_environment("LAST_LOOK_AUDITION").path_join(str(i)+".wav")) == OK,"export score")
	g.queue_free()
	await create_timer(0.35).timeout
	quit(int(failed))

class_name BoneAudio
extends Node
## Fully offline procedural audio. No asset files, no network.

const MUSIC_RATE := 12000
const SFX_RATE := 16000

var enabled := true
var _music_on := true
var _sfx_on := true
var _music_player: AudioStreamPlayer
var _pool: Array = []
var _pool_idx := 0
var _streams: Dictionary = {}
var _music: Dictionary = {}
var _cooldowns: Dictionary = {}
var _track := ""
var _built := false
var _rng := RandomNumberGenerator.new()

const SFX_CFG := {
	"click": {"cd": 0.04, "db": -14.0},
	"select": {"cd": 0.04, "db": -14.0},
	"deny": {"cd": 0.12, "db": -12.0},
	"buy": {"cd": 0.10, "db": -10.0},
	"shoot": {"cd": 0.07, "db": -22.0},
	"moth": {"cd": 0.07, "db": -22.0},
	"chain": {"cd": 0.09, "db": -20.0},
	"hit": {"cd": 0.05, "db": -22.0},
	"kill": {"cd": 0.055, "db": -21.0},
	"hurt": {"cd": 0.14, "db": -12.0},
	"pickup": {"cd": 0.05, "db": -22.0},
	"cinder": {"cd": 0.075, "db": -14.0},
	"boom": {"cd": 0.10, "db": -15.0},
	"burst": {"cd": 0.15, "db": -8.0},
	"levelup": {"cd": 0.25, "db": -10.0},
	"awaken": {"cd": 0.4, "db": -7.0},
	"boss": {"cd": 1.0, "db": -6.0},
	"boss_down": {"cd": 0.8, "db": -6.0},
	"victory": {"cd": 1.0, "db": -6.0},
	"defeat": {"cd": 1.0, "db": -7.0},
	"chest": {"cd": 0.2, "db": -12.0},
	"heal": {"cd": 0.16, "db": -15.0},
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = -19.0
	add_child(_music_player)
	for i in range(7):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_rng.seed = 7331
	if not enabled or DisplayServer.get_name() == "headless":
		_built = false
		return
	_build_all()
	_built = true


func apply_settings(music_on: bool, sfx_on: bool) -> void:
	_music_on = music_on
	_sfx_on = sfx_on
	if _music_player != null:
		_music_player.stream_paused = not _music_on
		if not _music_on:
			_music_player.stop()
		elif _track != "" and _music_on:
			_start_track(_track)


func set_track(track: String) -> void:
	_track = track
	if not _built or not _music_on:
		return
	_start_track(track)


func _start_track(track: String) -> void:
	if not _music.has(track):
		_music_player.stop()
		return
	if _music_player.playing and _music_player.stream == _music[track]:
		return
	_music_player.stream = _music[track]
	_music_player.volume_db = -19.0 if track == "run" else (-23.0 if track == "menu" else -19.0)
	_music_player.play()


func play(name: String, pitch: float = 1.0) -> void:
	if not _built or not _sfx_on or not _streams.has(name):
		return
	var cfg: Dictionary = SFX_CFG.get(name, {"cd": 0.05, "db": -16.0})
	var now: float = Time.get_ticks_msec() / 1000.0
	var last: float = float(_cooldowns.get(name, -10.0))
	if now - last < float(cfg["cd"]):
		return
	_cooldowns[name] = now
	var p: AudioStreamPlayer = _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	p.stream = _streams[name]
	p.pitch_scale = clampf(pitch, 0.6, 1.6)
	p.volume_db = float(cfg["db"])
	p.play()


# ---------------------------------------------------------------------------
# Synthesis helpers
# ---------------------------------------------------------------------------

func _to_wav(samples: PackedFloat32Array, rate: int, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v: int = int(clampf(samples[i], -1.0, 1.0) * 31000.0)
		bytes.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


func _wave(phase: float, kind: String) -> float:
	match kind:
		"tri":
			return 2.0 / PI * asin(sin(phase))
		"soft":
			return sin(phase) + 0.22 * sin(phase * 2.0)
		"saw":
			return 2.0 * (phase / TAU - floor(phase / TAU + 0.5))
		_:
			return sin(phase)


func _tone(dur: float, f0: float, f1: float, decay: float = 4.0, kind: String = "sine", noise: float = 0.0, vol: float = 0.5, attack: float = 0.004) -> AudioStreamWAV:
	var n: int = int(dur * SFX_RATE)
	var arr := PackedFloat32Array()
	arr.resize(n)
	var phase := 0.0
	for i in range(n):
		var tt: float = float(i) / float(SFX_RATE)
		var k: float = tt / max(0.001, dur)
		var f: float = lerpf(f0, f1, k)
		phase += TAU * f / float(SFX_RATE)
		var env: float = min(1.0, tt / max(0.0005, attack)) * exp(-decay * tt) * (1.0 - k * k * 0.15)
		var s: float = _wave(phase, kind) * (1.0 - noise) + _rng.randf_range(-1.0, 1.0) * noise
		arr[i] = s * env * vol
	return _to_wav(arr, SFX_RATE, false)


func _notes(total_dur: float, events: Array, noise_tail: float = 0.0, noise_vol: float = 0.0) -> AudioStreamWAV:
	# events: [[freq, start, dur, gain, kind, decay], ...]
	var n: int = int(total_dur * SFX_RATE)
	var arr := PackedFloat32Array()
	arr.resize(n)
	for ev in events:
		var freq: float = float(ev[0])
		var start: float = float(ev[1])
		var dur: float = float(ev[2])
		var gain: float = float(ev[3])
		var kind: String = String(ev[4]) if ev.size() > 4 else "sine"
		var decay: float = float(ev[5]) if ev.size() > 5 else 4.5
		var i0: int = int(start * SFX_RATE)
		var cnt: int = int(dur * SFX_RATE)
		var phase := 0.0
		for j in range(cnt):
			var idx: int = i0 + j
			if idx >= n:
				break
			var tt: float = float(j) / float(SFX_RATE)
			phase += TAU * freq / float(SFX_RATE)
			var env: float = min(1.0, tt / 0.004) * exp(-decay * tt)
			arr[idx] += _wave(phase, kind) * env * gain
	if noise_vol > 0.0:
		for i in range(n):
			var k: float = float(i) / float(n)
			arr[i] += _rng.randf_range(-1.0, 1.0) * noise_vol * exp(-float(noise_tail) * k) * (1.0 - k)
	return _to_wav(arr, SFX_RATE, false)


func _build_all() -> void:
	_build_sfx()
	_build_music()


func _build_sfx() -> void:
	_streams["click"] = _tone(0.07, 760.0, 560.0, 38.0, "sine", 0.0, 0.32)
	_streams["select"] = _tone(0.1, 520.0, 820.0, 26.0, "soft", 0.0, 0.34)
	_streams["deny"] = _tone(0.13, 170.0, 130.0, 16.0, "tri", 0.05, 0.34)
	_streams["buy"] = _notes(0.42, [[523.25, 0.0, 0.3, 0.3, "soft", 9.0], [659.25, 0.07, 0.3, 0.28, "soft", 9.0], [783.99, 0.14, 0.32, 0.28, "soft", 8.0], [1046.5, 0.21, 0.32, 0.22, "sine", 7.0]])
	_streams["shoot"] = _tone(0.075, 860.0, 420.0, 34.0, "sine", 0.06, 0.30)
	_streams["moth"] = _tone(0.06, 1400.0, 980.0, 40.0, "sine", 0.12, 0.26)
	_streams["chain"] = _tone(0.13, 1900.0, 620.0, 24.0, "tri", 0.42, 0.28)
	_streams["hit"] = _tone(0.055, 230.0, 120.0, 34.0, "tri", 0.15, 0.30)
	_streams["kill"] = _tone(0.075, 330.0, 140.0, 28.0, "sine", 0.1, 0.26)
	_streams["hurt"] = _tone(0.24, 150.0, 62.0, 11.0, "saw", 0.35, 0.42, 0.002)
	_streams["pickup"] = _tone(0.085, 1046.5, 1318.5, 26.0, "sine", 0.0, 0.24)
	# Cinder explosion: low thump + crackle noise
	_streams["cinder"] = _notes(0.3, [[92.0, 0.0, 0.26, 0.62, "sine", 10.0], [184.0, 0.0, 0.16, 0.2, "tri", 18.0]], 7.0, 0.5)
	_streams["boom"] = _notes(0.36, [[66.0, 0.0, 0.34, 0.7, "sine", 8.0], [132.0, 0.0, 0.2, 0.24, "tri", 14.0]], 6.0, 0.55)
	_streams["burst"] = _notes(0.6, [[55.0, 0.0, 0.58, 0.85, "sine", 6.0], [110.0, 0.0, 0.4, 0.3, "tri", 9.0], [660.0, 0.0, 0.4, 0.18, "sine", 8.0], [880.0, 0.04, 0.36, 0.14, "sine", 9.0]], 4.5, 0.6)
	_streams["levelup"] = _notes(0.6, [[440.0, 0.0, 0.34, 0.30, "soft", 6.0], [523.25, 0.08, 0.36, 0.30, "soft", 6.0], [659.25, 0.16, 0.38, 0.30, "soft", 5.5], [880.0, 0.24, 0.42, 0.34, "sine", 5.0]])
	_streams["awaken"] = _notes(0.95, [[220.0, 0.0, 0.9, 0.28, "soft", 3.2], [277.18, 0.0, 0.9, 0.22, "soft", 3.4], [329.63, 0.0, 0.9, 0.22, "soft", 3.4], [440.0, 0.05, 0.85, 0.26, "sine", 3.5], [659.25, 0.14, 0.8, 0.22, "sine", 4.0], [1318.5, 0.24, 0.65, 0.14, "sine", 5.0]])
	_streams["boss"] = _notes(1.05, [[82.41, 0.0, 1.0, 0.55, "sine", 3.0], [164.81, 0.0, 0.8, 0.26, "sine", 4.0], [247.2, 0.0, 0.6, 0.16, "tri", 5.0], [329.63, 0.02, 0.5, 0.10, "sine", 6.0]])
	_streams["boss_down"] = _notes(1.25, [[65.41, 0.0, 1.2, 0.6, "sine", 2.8], [130.81, 0.0, 1.0, 0.3, "tri", 3.8], [392.0, 0.04, 0.9, 0.18, "sine", 4.5], [523.25, 0.2, 0.9, 0.16, "sine", 4.0]], 3.0, 0.42)
	_streams["victory"] = _notes(1.9, [[261.63, 0.0, 1.8, 0.22, "soft", 1.8], [329.63, 0.0, 1.8, 0.20, "soft", 1.8], [392.0, 0.0, 1.8, 0.20, "soft", 1.8], [523.25, 0.16, 1.6, 0.24, "sine", 2.0], [659.25, 0.32, 1.5, 0.22, "sine", 2.2], [783.99, 0.48, 1.3, 0.22, "sine", 2.3], [1046.5, 0.66, 1.15, 0.20, "sine", 2.5]])
	_streams["defeat"] = _notes(1.6, [[220.0, 0.0, 1.5, 0.28, "soft", 1.8], [174.61, 0.22, 1.3, 0.26, "soft", 2.0], [146.83, 0.46, 1.1, 0.26, "soft", 2.2], [110.0, 0.72, 0.9, 0.30, "sine", 2.4]], 2.2, 0.18)
	_streams["chest"] = _notes(0.45, [[659.25, 0.0, 0.3, 0.26, "sine", 8.0], [880.0, 0.06, 0.3, 0.24, "sine", 8.0], [1318.5, 0.12, 0.32, 0.20, "sine", 8.0]])
	_streams["heal"] = _notes(0.34, [[523.25, 0.0, 0.3, 0.24, "soft", 7.0], [659.25, 0.07, 0.3, 0.22, "soft", 7.0], [783.99, 0.14, 0.3, 0.2, "soft", 7.0]])


func _build_music() -> void:
	_music["menu"] = _make_menu_loop()
	_music["run"] = _make_run_loop()
	_music["end"] = _music["menu"]


func _make_menu_loop() -> AudioStreamWAV:
	var dur := 8.0
	var n: int = int(dur * MUSIC_RATE)
	var arr := PackedFloat32Array()
	arr.resize(n)
	var base_freqs := [110.0, 164.81, 220.0, 261.63, 329.63]
	var gains := [0.22, 0.12, 0.14, 0.11, 0.08]
	# Snap frequencies so each voice completes an integer number of cycles over the loop.
	var fsnap: Array = []
	for f in base_freqs:
		fsnap.append(round(float(f) * dur) / dur)
	# Bell motif: [[freq, start, gain], ...]
	var bells := [[440.0, 0.4, 0.14], [523.25, 2.0, 0.12], [659.25, 3.5, 0.11], [493.88, 5.2, 0.10], [440.0, 6.4, 0.09]]
	for i in range(n):
		var tt: float = float(i) / float(MUSIC_RATE)
		var s := 0.0
		for v in range(fsnap.size()):
			var lfo: float = 0.72 + 0.28 * sin(TAU * tt / dur * (1.0 if v % 2 == 0 else 2.0) + float(v) * 1.1)
			s += sin(TAU * float(fsnap[v]) * tt + float(v) * 0.6) * float(gains[v]) * lfo
		# soft airy choir an octave up
		s += (sin(TAU * (round(523.25 * dur) / dur) * tt) + sin(TAU * (round(659.25 * dur) / dur) * tt)) * 0.032 * (0.6 + 0.4 * sin(TAU * tt / dur))
		for b in bells:
			var bt: float = tt - float(b[1])
			if bt >= 0.0 and bt < 2.2:
				var env: float = min(1.0, bt / 0.015) * exp(-3.4 * bt)
				s += (sin(TAU * float(b[0]) * bt) + 0.3 * sin(TAU * float(b[0]) * 2.0 * bt)) * float(b[2]) * env
		arr[i] = s * 0.82
	# short crossfade at the ends to hide phase seams
	var fade: int = int(0.02 * MUSIC_RATE)
	for j in range(fade):
		var a: float = float(j) / float(fade)
		arr[j] = arr[j] * a + arr[n - fade + j] * (1.0 - a)
	return _to_wav(arr, MUSIC_RATE, true)


func _make_run_loop() -> AudioStreamWAV:
	var dur := 8.0
	var n: int = int(dur * MUSIC_RATE)
	var arr := PackedFloat32Array()
	arr.resize(n)
	var pad_f := [110.0, 164.81, 220.0]
	var pad_g := [0.16, 0.10, 0.12]
	var arp_f := [220.0, 261.63, 329.63, 440.0, 392.0, 329.63, 261.63, 293.66]
	for i in range(n):
		var tt: float = float(i) / float(MUSIC_RATE)
		var s := 0.0
		# Pad
		for v in range(3):
			s += sin(TAU * float(pad_f[v]) * tt + float(v)) * float(pad_g[v]) * (0.75 + 0.25 * sin(TAU * tt * 0.25 + float(v)))
		# Bass pulse every 0.5s, A1/A1/F1/G1
		var beat: float = fmod(tt, 0.5)
		var bar4: int = int(tt / 2.0) % 4
		var bass_f: float = [55.0, 55.0, 43.65, 49.0][bar4]
		s += sin(TAU * bass_f * beat) * 0.34 * exp(-7.5 * beat) * min(1.0, beat / 0.008)
		# Arp 16th notes (0.25s)
		var step: float = fmod(tt, 0.25)
		var si: int = int(tt / 0.25) % arp_f.size()
		var af: float = float(arp_f[si]) * (1.0 if (int(tt / 2.0) % 2 == 0) else 0.75)
		var aenv: float = exp(-10.0 * step) * min(1.0, step / 0.006)
		s += (sin(TAU * af * step) + 0.25 * sin(TAU * af * 2.0 * step)) * 0.075 * aenv
		# Distant bell each 4s
		var bell_t: float = fmod(tt, 4.0)
		if bell_t < 1.8:
			s += (sin(TAU * 330.0 * bell_t) + 0.4 * sin(TAU * 660.0 * bell_t)) * 0.04 * exp(-3.6 * bell_t) * min(1.0, bell_t / 0.02)
		arr[i] = s * 0.9
	return _to_wav(arr, MUSIC_RATE, true)
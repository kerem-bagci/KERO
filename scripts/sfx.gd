class_name SoundFX
extends Node

## Lightweight procedural sound synthesizer using in-memory AudioStreamWAV.
## Requires zero external audio assets.

const SAMPLE_RATE := 22050

var muted: bool = false

var _player_pool: Array[AudioStreamPlayer] = []
var _pickup_stream: AudioStreamWAV
var _place_stream: AudioStreamWAV
var _invalid_stream: AudioStreamWAV
var _game_over_stream: AudioStreamWAV


func _ready() -> void:
	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_player_pool.append(p)

	_pickup_stream = _make_tone(340.0, 480.0, 0.055, 0.35)
	_place_stream = _make_tone(260.0, 170.0, 0.075, 0.45)
	_invalid_stream = _make_tone(170.0, 120.0, 0.11, 0.35)
	_game_over_stream = _make_arpeggio([392.0, 349.23, 311.13, 261.63], 0.11, 0.35)


func play_pickup() -> void:
	_play(_pickup_stream)


func play_place() -> void:
	_play(_place_stream)


func play_invalid() -> void:
	_play(_invalid_stream)


func play_clear() -> void:
	_play(_make_arpeggio([523.25, 659.25], 0.075, 0.42))


func play_combo(combo: int) -> void:
	# Bright celebratory rising fanfare + sustained bell chord distinct from normal clear
	var semitone_shift := float(mini(maxi(0, combo - 2), 6))
	var pitch_mul := pow(2.0, semitone_shift / 12.0)
	_play(_make_combo_fanfare(pitch_mul))


func play_game_over() -> void:
	_play(_game_over_stream)


func _play(stream: AudioStreamWAV) -> void:
	if muted or stream == null:
		return
	for p: AudioStreamPlayer in _player_pool:
		if not p.playing:
			p.stream = stream
			p.play()
			return
	# Fallback: reuse first player
	_player_pool[0].stream = stream
	_player_pool[0].play()


func _make_tone(start_freq: float, end_freq: float, duration: float, amp: float) -> AudioStreamWAV:
	var sample_count := int(float(SAMPLE_RATE) * duration)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var phase := 0.0
	for i in range(sample_count):
		var t := float(i) / float(maxi(1, sample_count - 1))
		var freq := lerpf(start_freq, end_freq, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := sin(t * PI) # smooth fade-in and fade-out
		var val := sin(phase) * amp * env
		var s := clampi(int(val * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, s)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _make_arpeggio(freqs: Array[float], note_dur: float, amp: float) -> AudioStreamWAV:
	var samples_per_note := int(float(SAMPLE_RATE) * note_dur)
	var total_samples := samples_per_note * freqs.size()
	var data := PackedByteArray()
	data.resize(total_samples * 2)

	var idx := 0
	for freq: float in freqs:
		var phase := 0.0
		for i in range(samples_per_note):
			var t := float(i) / float(maxi(1, samples_per_note - 1))
			phase += TAU * freq / float(SAMPLE_RATE)
			var env := (1.0 - t) * minf(1.0, t * 10.0)
			var val := (sin(phase) * 0.75 + sin(phase * 2.0) * 0.25) * amp * env
			var s := clampi(int(val * 32767.0), -32768, 32767)
			data.encode_s16(idx * 2, s)
			idx += 1

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _make_combo_fanfare(pitch_mul: float) -> AudioStreamWAV:
	var step_freqs: Array[float] = [523.25, 659.25, 783.99, 1046.50]
	var note_dur := 0.055
	var tail_dur := 0.24
	var samples_per_note := int(float(SAMPLE_RATE) * note_dur)
	var tail_samples := int(float(SAMPLE_RATE) * tail_dur)
	var total_samples := samples_per_note * step_freqs.size() + tail_samples

	var data := PackedByteArray()
	data.resize(total_samples * 2)

	var idx := 0
	for freq: float in step_freqs:
		var f := freq * pitch_mul
		var phase := 0.0
		for i in range(samples_per_note):
			var t := float(i) / float(maxi(1, samples_per_note - 1))
			phase += TAU * f / float(SAMPLE_RATE)
			var env := minf(1.0, t * 12.0) * (1.0 - t * 0.35)
			var val := (sin(phase) * 0.7 + sin(phase * 2.0) * 0.2 + sin(phase * 3.0) * 0.1) * 0.45 * env
			var s := clampi(int(val * 32767.0), -32768, 32767)
			data.encode_s16(idx * 2, s)
			idx += 1

	# Final shimmering major chord tail
	var c1 := 523.25 * pitch_mul
	var c2 := 783.99 * pitch_mul
	var c3 := 1046.50 * pitch_mul
	var p1 := 0.0
	var p2 := 0.0
	var p3 := 0.0
	for i in range(tail_samples):
		var t := float(i) / float(maxi(1, tail_samples - 1))
		p1 += TAU * c1 / float(SAMPLE_RATE)
		p2 += TAU * c2 / float(SAMPLE_RATE)
		p3 += TAU * c3 / float(SAMPLE_RATE)
		var env := (1.0 - t) * (1.0 - t)
		var val := (sin(p1) * 0.3 + sin(p2) * 0.3 + sin(p3) * 0.4) * 0.48 * env
		var s := clampi(int(val * 32767.0), -32768, 32767)
		data.encode_s16(idx * 2, s)
		idx += 1

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav

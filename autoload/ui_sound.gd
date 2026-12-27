extends Node
## Zero-asset procedural arcane UI sound synth routed through the SFX Audio Bus.
## Automatically replaced/upgraded once Kenney Interface Sounds WAVs are imported.

const SAMPLE_RATE := 22050

var _player: AudioStreamPlayer
var _streams: Dictionary = {}


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.bus = &"SFX"
	_player.volume_db = -6.0
	add_child(_player)

	_streams["hover"] = _make_tone(640.0, 760.0, 0.045, 0.16, 0.005)
	_streams["tab"] = _make_chime([392.0, 587.33], 0.11, 0.22)
	_streams["select"] = _make_chime([523.25, 783.99], 0.14, 0.26)
	_streams["back"] = _make_tone(420.0, 240.0, 0.10, 0.20, 0.004)
	_streams["save"] = _make_chime([440.0, 554.37, 659.25], 0.22, 0.24)
	_streams["error"] = _make_tone(190.0, 145.0, 0.16, 0.25, 0.008)


func _play(key: String) -> void:
	if not _streams.has(key) or _player == null:
		return
	_player.stream = _streams[key]
	_player.play()


func play_hover() -> void:
	_play("hover")

func play_tab() -> void:
	_play("tab")
	InputHelper.rumble_ui_tick()

func play_select() -> void:
	_play("select")
	InputHelper.rumble_ui_tick()

func play_back() -> void:
	_play("back")

func play_save() -> void:
	_play("save")
	InputHelper.rumble_curb()

func play_error() -> void:
	_play("error")


func _make_tone(freq_start: float, freq_end: float, duration: float, amp: float, attack: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var frac := float(i) / float(max(count - 1, 1))
		var freq := lerpf(freq_start, freq_end, frac)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := 1.0
		if t < attack:
			env = t / maxf(attack, 0.0001)
		else:
			env = pow(1.0 - frac, 1.8)
		var s := sin(phase) * env * amp
		var sample_i16 := int(clampf(s, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample_i16)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _make_chime(freqs: Array, duration: float, amp: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var frac := float(i) / float(max(count - 1, 1))
		var t := float(i) / float(SAMPLE_RATE)
		var env := minf(t / 0.008, 1.0) * pow(1.0 - frac, 2.0)
		var s := 0.0
		for idx in freqs.size():
			var f := float(freqs[idx])
			s += sin(TAU * f * t) / float(freqs.size())
		var sample_i16 := int(clampf(s * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample_i16)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav

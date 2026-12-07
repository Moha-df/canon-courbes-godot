class_name Sons
extends Node
## Bruitages fabriqués par le code (pas de fichier audio) : des sinus et du bruit qui s'éteignent.

const FREQ := 22050

var _flux := {}
var _lecteurs: Array[AudioStreamPlayer] = []
var _suivant := 0


func _ready() -> void:
	for i in 12:
		var l := AudioStreamPlayer.new()
		add_child(l)
		_lecteurs.append(l)
	_flux["tir"] = _tir()
	_flux["impact"] = _impact()
	_flux["touche"] = _cloche(880.0, 0.7)
	_flux["anneau"] = _glissando(520.0, 1560.0, 0.45)
	_flux["rate"] = _glissando(260.0, 120.0, 0.25, 0.25)
	_flux["bip"] = _cloche(660.0, 0.15)
	_flux["go"] = _cloche(990.0, 0.5)
	_flux["fin"] = _arpege([523.0, 659.0, 784.0, 1047.0, 1319.0])


func jouer(nom: String, hauteur := 1.0, volume_db := 0.0) -> void:
	var l := _lecteurs[_suivant]
	_suivant = (_suivant + 1) % _lecteurs.size()
	l.stream = _flux[nom]
	l.pitch_scale = hauteur
	l.volume_db = volume_db
	l.play()


func _wav(s: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(s.size() * 2)
	for i in s.size():
		data.encode_s16(i * 2, int(clampf(s[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = FREQ
	w.stereo = false
	w.data = data
	return w


# Coup de canon : bruit filtré + grave qui descend
func _tir() -> AudioStreamWAV:
	var s := PackedFloat32Array()
	var filtre := 0.0
	var phase := 0.0
	for i in int(0.6 * FREQ):
		var t := float(i) / FREQ
		filtre += (randf_range(-1.0, 1.0) - filtre) * 0.2
		phase += TAU * (45.0 + 90.0 * exp(-t * 18.0)) / FREQ
		s.append(filtre * 1.4 * exp(-t * 9.0) + sin(phase) * 0.9 * exp(-t * 6.0))
	return _wav(s)


func _impact() -> AudioStreamWAV:
	var s := PackedFloat32Array()
	var filtre := 0.0
	var phase := 0.0
	for i in int(0.3 * FREQ):
		var t := float(i) / FREQ
		filtre += (randf_range(-1.0, 1.0) - filtre) * 0.35
		phase += TAU * 80.0 / FREQ
		s.append(filtre * exp(-t * 22.0) + sin(phase) * 0.6 * exp(-t * 14.0))
	return _wav(s)


# Cloche : fondamentale + deux harmoniques qui s'éteignent
func _cloche(f: float, duree: float) -> AudioStreamWAV:
	var s := PackedFloat32Array()
	for i in int(duree * FREQ):
		var t := float(i) / FREQ
		var w := TAU * f * t
		var env := exp(-t * 6.0) * minf(t * 300.0, 1.0)
		s.append((sin(w) * 0.55 + sin(2.0 * w) * 0.25 + sin(3.01 * w) * 0.12) * env)
	return _wav(s)


func _glissando(f0: float, f1: float, duree: float, volume := 0.5) -> AudioStreamWAV:
	var s := PackedFloat32Array()
	var phase := 0.0
	var n := int(duree * FREQ)
	for i in n:
		var t := float(i) / FREQ
		phase += TAU * lerpf(f0, f1, float(i) / n) / FREQ
		var env := minf(t * 100.0, 1.0) * (1.0 - float(i) / n)
		s.append((sin(phase) + 0.3 * sin(phase * 1.5)) * volume * env)
	return _wav(s)


func _arpege(notes: Array[float]) -> AudioStreamWAV:
	var s := PackedFloat32Array()
	s.resize(int((notes.size() * 0.12 + 0.8) * FREQ))
	for k in notes.size():
		var debut := int(k * 0.12 * FREQ)
		for i in int(0.8 * FREQ):
			var t := float(i) / FREQ
			s[debut + i] += sin(TAU * notes[k] * t) * 0.35 * exp(-t * 4.0) * minf(t * 300.0, 1.0)
	return _wav(s)

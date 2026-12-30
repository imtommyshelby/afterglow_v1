// The music, the same for every surface. city/city.gd sets these four times a frame at most.
global uniform vec4 music;    // bass, mids, highs, energy: 0 to 1
global uniform vec4 pulse;    // beat, how far the wave of a drop has come in metres, its strength, 0 = no music at all
global uniform vec4 music_at; // where that wave started, and the beat clock

// A ring of light that runs outward through the whole city when a drop lands
float drop_wave(vec3 at) {
	if (pulse.z <= 0.0) {
		return 0.0; // no drop: costs nothing
	}
	float behind = pulse.y - length(at.xz - music_at.xz);
	return pulse.z * smoothstep(-8.0, 5.0, behind) * exp(-max(behind, 0.0) / 55.0);
}

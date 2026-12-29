package backend;

/** Converte charts da Psych Engine (antigos e psych_v1) pro formato da Poop Engine, só na memória. */
class PsychChart {
	public static function convert(c:Dynamic):Dynamic {
		if (c == null || c.notes == null)
			return c;
		var absolute = c.format != null && StringTools.startsWith(Std.string(c.format), "psych_v1");
		var events:Array<Dynamic> = events(c.events);
		var bpm:Float = c.bpm != null ? c.bpm : 100;
		var time = 0.0;
		var sections:Array<Dynamic> = c.notes;
		for (sec in sections) {
			if (sec.changeBPM == true && sec.bpm != null && sec.bpm != bpm) {
				bpm = sec.bpm;
				events.push({t: time, e: "Change BPM", v1: Std.string(bpm), v2: ""});
				Reflect.deleteField(sec, "changeBPM");
			}
			var beats:Float = sec.sectionBeats != null ? sec.sectionBeats : (sec.lengthInSteps != null ? sec.lengthInSteps / 4 : 4);
			time += beats * 60000 / bpm;

			var notes:Array<Dynamic> = [];
			var old:Array<Dynamic> = sec.sectionNotes != null ? sec.sectionNotes : null;
			if (old == null)
				continue;
			for (n in old) {
				var a:Array<Dynamic> = n;
				var lane = Std.int(a[1]);
				if (lane < 0) { // evento guardado como nota (Psych bem antiga)
					events.push({t: a[0], e: Std.string(a[2]), v1: str(a[3]), v2: str(a[4])});
					continue;
				}
				// psych_v1: 0-3 é sempre o jogador; aqui depende do mustHitSection
				if (absolute && sec.mustHitSection != true)
					lane = (lane + 4) % 8;
				// número em a[3] é o slot de personagem; texto é o tipo de nota
				var note:Array<Dynamic> = [a[0], lane, a[2] != null ? a[2] : 0];
				if (a.length > 3 && Std.isOfType(a[3], Int))
					note.push(a[3]);
				else if (a.length > 3 && Std.isOfType(a[3], String)) {
					note.push(-1);
					note.push(a[3]);
				} else if (a.length > 4) { // chart já convertido
					note.push(a[3]);
					note.push(a[4]);
				}
				notes.push(note);
			}
			sec.sectionNotes = notes;
		}
		c.events = events;
		// senão o editor salvaria o campo e as notas seriam invertidas de novo
		Reflect.deleteField(c, "format");
		return c;
	}

	/** [tempo, [[nome, v1, v2], ...]] vira {t, e, v1, v2}; o que já é objeto passa direto. */
	public static function events(list:Dynamic):Array<Dynamic> {
		var out:Array<Dynamic> = [];
		if (list == null)
			return out;
		var arr:Array<Dynamic> = list;
		for (ev in arr) {
			if (!Std.isOfType(ev, Array)) {
				out.push(ev);
				continue;
			}
			var group:Array<Dynamic> = ev[1];
			for (g in group)
				out.push({t: ev[0], e: Std.string(g[0]), v1: str(g[1]), v2: str(g[2])});
		}
		return out;
	}

	static function str(v:Dynamic):String
		return v == null ? "" : Std.string(v);
}

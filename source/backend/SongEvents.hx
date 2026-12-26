package backend;

typedef SongEv = {t:Float, name:String, p:Array<Dynamic>};

// songs/<id>/camera.json  -> só eventos de câmera (formato da Codename: {name, time, params})
// songs/<id>/events.json  -> o resto ({t, e, v1, v2})
// Se um dos arquivos não existir, usa os eventos antigos de dentro do chart.
class SongEvents {
	public static function load(id:String, chart:Dynamic, bpm:Float):Array<SongEv> {
		var old:Array<Dynamic> = chart != null && chart.events != null ? chart.events : [];
		var out:Array<SongEv> = [];

		var other:Dynamic = Paths.json('songs/$id/events.json');
		if (other == null)
			other = Paths.json('data/$id/events.json');
		// a Psych SOMA o events.json com os eventos de dentro do chart; o nosso substitui
		var psych = false;
		if (other != null) {
			if (other.song != null) {
				other = other.song;
				psych = true;
			}
			var first:Dynamic = other.events != null ? other.events[0] : null;
			if (first != null && Std.isOfType(first, Array))
				psych = true;
			PsychChart.convert(other);
		}
		var inChart = old.filter(function(e) return !isCam(Std.string(e.e)));
		var list:Array<Dynamic> = other != null && other.events != null ? PsychChart.events(other.events) : inChart;
		if (psych && list != inChart)
			list = list.concat(inChart);
		for (e in list)
			out.push({t: e.t, name: Std.string(e.e), p: [str(e.v1), str(e.v2)]});

		var cam:Dynamic = Paths.json('songs/$id/camera.json');
		if (cam != null && cam.events != null) {
			var arr:Array<Dynamic> = cam.events;
			for (e in arr) {
				var p:Array<Dynamic> = e.params != null ? e.params : [];
				out.push({t: e.time, name: Std.string(e.name), p: p.copy()});
			}
		} else {
			for (e in old) {
				var name = Std.string(e.e);
				if (isCam(name))
					out.push({t: e.t, name: name, p: fromOld(name, str(e.v1), str(e.v2), 15000 / bpmAt(out, e.t, bpm))});
			}
		}
		sort(out);
		return out;
	}

	// ordem estável: eventos no mesmo tempo continuam na ordem do arquivo
	public static function sort(list:Array<SongEv>):Void
		haxe.ds.ArraySort.sort(list, function(a, b) return a.t < b.t ? -1 : (a.t > b.t ? 1 : 0));

	public static function isCam(name:String):Bool {
		var d = EventDefs.get(name);
		return d != null ? d.camera : StringTools.startsWith(name, "Camera");
	}

	public static function num(v:Dynamic, def:Float):Float {
		var f = Std.parseFloat(Std.string(v));
		return Math.isNaN(f) ? def : f;
	}

	static function str(v:Dynamic):String
		return v == null ? "" : Std.string(v);

	static function bpmAt(list:Array<SongEv>, t:Float, bpm:Float):Float {
		var best = -1.0;
		for (e in list)
			if (e.name == "Change BPM" && e.t <= t && e.t >= best && num(e.p[0], 0) > 0) {
				best = e.t;
				bpm = num(e.p[0], bpm);
			}
		return bpm;
	}

	// converte os eventos de câmera antigos (v1/v2, duração em segundos)
	static function fromOld(name:String, v1:String, v2:String, stepMs:Float):Array<Dynamic> {
		switch (name) {
			case "Camera Zoom":
				var d = num(v2, 0);
				return [d > 0, num(v1, 0.9), "camGame", d * 1000 / stepMs, "quad", "InOut", "direct", false];
			case "Camera Flash":
				var col = Std.parseInt("0x" + v1);
				return [false, col == null ? -1 : (0xFF000000 | col), num(v2, 0.5) * 1000 / stepMs, "camHUD"];
			case "Camera Focus":
				return [Std.int(num(v1, -1))];
			default:
				return [num(v1, 0), num(v2, 0)];
		}
	}
}

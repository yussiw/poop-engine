package backend;

// Formato novo: songs/<id>/meta.json + audio/ + charts/ + scripts/
// Formato antigo: songs/<id>/chart.json + Inst.ogg
class Song {
	public static function meta(id:String):Dynamic
		return Paths.json('songs/$id/meta.json');

	public static function isNew(id:String):Bool
		return Paths.exists('songs/$id/meta.json');

	// songlist.json: aceita "id" sozinho ou {id, name, icon}
	public static function list():Array<Dynamic> {
		var raw:Array<Dynamic> = Paths.json("data/songlist.json");
		var out:Array<Dynamic> = [];
		if (raw == null)
			return out;
		for (e in raw) {
			var id:String = Std.isOfType(e, String) ? e : Std.string(e.id);
			var listName:Dynamic = Std.isOfType(e, String) ? null : e.name;
			var listIcon:Dynamic = Std.isOfType(e, String) ? null : e.icon;
			var m:Dynamic = meta(id);
			out.push({
				id: id,
				name: m != null && m.name != null ? m.name : (listName != null ? listName : id),
				icon: m != null && m.icon != null ? m.icon : (listIcon != null ? listIcon : "face"),
				color: m != null ? parseColor(m.color) : null
			});
		}
		return out;
	}

	// aceita "#9550C8" ou [149, 80, 200]
	static function parseColor(v:Dynamic):Null<Int> {
		if (v == null)
			return null;
		if (Std.isOfType(v, String)) {
			var n = Std.parseInt("0x" + StringTools.replace(v, "#", ""));
			return n == null ? null : 0xFF000000 | n;
		}
		var c:Array<Int> = v;
		return 0xFF000000 | (c[0] << 16) | (c[1] << 8) | c[2];
	}

	// secao curta: {"bf": [...]} ou {"dad": [...]} no lugar de mustHitSection + sectionNotes
	static function expand(sections:Array<Dynamic>):Array<Dynamic> {
		var out:Array<Dynamic> = [];
		for (s in sections) {
			if (s.sectionNotes != null) {
				out.push(s);
				continue;
			}
			var must:Bool = !Reflect.hasField(s, "dad");
			var list:Dynamic = must ? s.bf : s.dad;
			out.push({mustHitSection: must, sectionNotes: list != null ? list : []});
		}
		return out;
	}

	// Psych: data/<id>/<id>[-dificuldade].json
	static function psychPath(id:String, diff:String):String
		return 'data/$id/$id' + (diff == "normal" ? "" : '-$diff') + ".json";

	/** Existe chart antigo (nosso ou da Psych) pra essa música? */
	public static function hasChart(id:String, diff:String):Bool
		return Paths.exists('songs/$id/chart.json') || Paths.exists(psychPath(id, diff)) || Paths.exists(psychPath(id, "normal"));

	public static function difficulties(id:String):Array<String> {
		var m:Dynamic = meta(id);
		if (m != null && m.difficulties != null) {
			var d:Array<String> = m.difficulties;
			if (d.length > 0)
				return d;
		}
		if (m == null && !Paths.exists('songs/$id/chart.json')) {
			var found = ["easy", "normal", "hard"].filter(function(d) return Paths.exists(psychPath(id, d)));
			if (found.length > 0)
				return found;
		}
		return ["normal"];
	}

	public static function chart(id:String, diff:String):Dynamic {
		var m:Dynamic = meta(id);
		var path = m != null ? 'songs/$id/charts/$diff.json' : 'songs/$id/chart.json';
		if (m == null && !Paths.exists(path))
			path = Paths.exists(psychPath(id, diff)) ? psychPath(id, diff) : psychPath(id, "normal");
		var file:Dynamic = Paths.json(path);
		if (file == null)
			file = {notes: []};
		var data:Dynamic = (file.song != null && !Std.isOfType(file.song, String)) ? file.song : file;
		if (m == null)
			return PsychChart.convert(data);

		// meta vale como padrao; o chart da dificuldade pode sobrescrever
		var out:Dynamic = {};
		for (f in ["bpm", "speed", "player1", "player2", "stage"])
			if (Reflect.field(m, f) != null)
				Reflect.setField(out, f, Reflect.field(m, f));
		for (f in Reflect.fields(data))
			Reflect.setField(out, f, Reflect.field(data, f));
		if (out.notes != null)
			out.notes = expand(out.notes);
		out.song = m.name != null ? m.name : id;
		if (out.player1 == null)
			out.player1 = "bf";
		if (out.player2 == null)
			out.player2 = "dad";
		return out;
	}

	public static function audioPath(id:String, file:String):String
		return isNew(id) ? 'songs/$id/audio/$file.ogg' : 'songs/$id/$file.ogg';

	// score do "normal" continua com o id puro pra nao perder recordes
	public static function scoreId(id:String, diff:String):String
		return diff == "normal" ? id : '$id-$diff';
}
package backend;

// Aceita o formato antigo e o curto e devolve sempre o formato completo.
class CharData {
	public static function load(id:String):Dynamic {
		var d:Dynamic = Paths.json('data/characters/$id.json');
		if (d == null)
			return null;

		// "#AF66CE" -> [175, 102, 206]
		if (Std.isOfType(d.healthColor, String)) {
			var h:String = StringTools.replace(d.healthColor, "#", "");
			d.healthColor = [for (i in 0...3) Std.parseInt("0x" + h.substr(i * 2, 2))];
		}

		// {"idle": "prefixo", "singUP": ["prefixo", x, y]}
		if (d.anims != null && !Std.isOfType(d.anims, Array)) {
			var out:Array<Dynamic> = [];
			for (name in Reflect.fields(d.anims)) {
				var v:Dynamic = Reflect.field(d.anims, name);
				var a:Dynamic;
				if (Std.isOfType(v, String))
					a = {prefix: v};
				else if (Std.isOfType(v, Array))
					a = {prefix: v[0], offsets: [v.length > 1 ? v[1] : 0, v.length > 2 ? v[2] : 0]};
				else
					a = v;
				a.name = name;
				if (a.fps == null)
					a.fps = 24;
				if (a.offsets == null)
					a.offsets = [0, 0];
				out.push(a);
			}
			d.anims = out;
		}
		return d;
	}
}
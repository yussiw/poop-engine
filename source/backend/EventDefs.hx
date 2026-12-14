package backend;

import objects.Character;

typedef EvField = {label:String, kind:Int, def:Dynamic, step:Float, min:Float, max:Float, opts:Array<String>};
typedef EvDef = {name:String, label:String, short:String, color:Int, camera:Bool, fields:Array<EvField>};

// kind: 0 número, 1 lista, 2 personagem, 3 sim/não
class EventDefs {
	static function num(label:String, def:Float, step:Float, min:Float, max:Float):EvField
		return {label: label, kind: 0, def: def, step: step, min: min, max: max, opts: null};

	static function opt(label:String, opts:Array<String>, ?def:String):EvField
		return {label: label, kind: 1, def: def != null ? def : opts[0], step: 1, min: 0, max: 0, opts: opts};

	static function chr(label:String):EvField
		return {label: label, kind: 2, def: "bf", step: 1, min: 0, max: 0, opts: null};

	static function bool(label:String, def:Bool):EvField
		return {label: label, kind: 3, def: def, step: 1, min: 0, max: 0, opts: null};

	static function ev(name:String, label:String, short:String, color:Int, camera:Bool, fields:Array<EvField>):EvDef
		return {name: name, label: label, short: short, color: color, camera: camera, fields: fields};

	static final EASES:Array<String> = ["CLASSIC", "linear", "quad", "cube", "quart", "quint", "sine", "expo", "circ", "back", "elastic", "bounce"];
	static final DIRS:Array<String> = ["In", "Out", "InOut"];

	public static var LIST:Array<EvDef> = [
		ev("Camera Movement", "Mover p/ personagem", "MOV", 0xFF4C8DFF, true, [
			num("Slot (0 op, 1 bf)", 1, 1, 0, 7), bool("Suave", true), num("Duração (steps)", 4, 0.25, 0, 512),
			opt("Curva", EASES), opt("Direção", DIRS, "Out"), num("Offset X", 0, 5, -5000, 5000), num("Offset Y", 0, 5, -5000, 5000)
		]),
		ev("Camera Position", "Posição livre", "POS", 0xFF39C5CF, true, [
			num("X", 640, 10, -10000, 10000), num("Y", 360, 10, -10000, 10000), bool("Suave", true), num("Duração (steps)", 4, 0.25, 0, 512),
			opt("Curva", EASES), opt("Direção", DIRS, "Out"), bool("Relativo ao atual", false)
		]),
		ev("Camera Zoom", "Zoom da câmera", "ZM", 0xFF3FB950, true, [
			bool("Suave", true), num("Zoom", 0.9, 0.05, 0.1, 10), opt("Câmera", ["camGame", "camHUD"]), num("Duração (steps)", 4, 0.25, 0, 512),
			opt("Curva", EASES.slice(1), "quad"), opt("Direção", DIRS, "Out"), opt("Modo", ["direct", "stage"]), bool("Multiplicar", false)
		]),
		ev("Camera Flash", "Flash", "FLS", 0xFFBFC7D5, true, [
			bool("Invertido", false), opt("Cor", ["-1", "-16777216", "-65536", "-16776961", "-16711936", "-256"]), num("Duração (steps)", 4, 0.25, 0.25, 128), opt("Câmera", ["camHUD", "camGame"])
		]),
		ev("Camera Shake", "Tremer câmera", "SHK", 0xFFE5534B, true, [num("Intensidade", 0.01, 0.005, 0, 0.1), num("Duração (s)", 0.3, 0.1, 0.1, 5)]),
		ev("Zoom Bump", "Pulso de zoom", "BMP", 0xFFD29922, true, [num("Zoom do jogo (+)", 0.03, 0.01, -0.5, 0.5), num("Zoom do HUD (+)", 0.05, 0.01, -0.5, 0.5)]),
		ev("Camera Focus", "Foco da câmera (antigo)", "CAM", 0xFF6E7BFF, true, [num("Slot (-1 = auto)", -1, 1, -1, 7)]),
		ev("HUD Alpha", "Opacidade do HUD", "HUD", 0xFFA371F7, false, [num("Opacidade", 0, 0.1, 0, 1), num("Duração (s)", 0.5, 0.1, 0, 10)]),
		ev("Change BPM", "Mudar BPM", "BPM", 0xFFDB6D28, false, [num("BPM", 120, 1, 20, 400)]),
		ev("Scroll Speed", "Velocidade das notas", "SPD", 0xFF39C5CF, false, [num("Velocidade", 2, 0.1, 0.5, 6), num("Duração (s)", 0, 0.5, 0, 20)]),
		ev("Change Character", "Trocar personagem", "CHR", 0xFFF778BA, false, [num("Slot", 1, 1, 0, 7), chr("Personagem")]),
		ev("Play Anim", "Animação", "ANM", 0xFF56D364, false, [num("Slot", 1, 1, 0, 7), opt("Animação", ["hey", "idle", "singLEFT", "singDOWN", "singUP", "singRIGHT"])])
	];

	public static function defaults(d:EvDef):Array<Dynamic>
		return [for (f in d.fields) f.def];

	public static function get(name:String):EvDef {
		for (d in LIST)
			if (d.name == name)
				return d;
		return null;
	}

	public static function charIds():Array<String> {
		var out:Array<String> = [];
		for (p in Paths.list("data/characters", "json")) {
			var n = p.substr(p.lastIndexOf("/") + 1);
			n = n.substr(0, n.length - 5);
			if (out.indexOf(n) < 0)
				out.push(n);
		}
		out.sort(function(a, b) return a < b ? -1 : (a > b ? 1 : 0));
		return out;
	}

	public static function fmt(v:Float):String
		return Std.string(Math.round(v * 1000) / 1000);

	public static function stepVal(f:EvField, cur:Dynamic, dir:Int, big:Bool):Dynamic {
		if (f.kind == 3)
			return !(cur == true || cur == "true");
		var o:Array<String> = f.kind == 1 ? f.opts : (f.kind == 2 ? charIds() : null);
		if (o != null) {
			if (o.length == 0)
				return cur;
			var i = o.indexOf(Std.string(cur));
			i = i < 0 ? 0 : (i + dir + o.length) % o.length;
			var n = Std.parseInt(o[i]); // cor do flash é salva como número
			return n != null && Std.string(n) == o[i] ? (n : Dynamic) : o[i];
		}
		var v = Std.parseFloat(Std.string(cur));
		if (Math.isNaN(v))
			v = f.def;
		v += dir * f.step * (big ? 5 : 1);
		return Math.round(Math.max(f.min, Math.min(f.max, v)) * 1000) / 1000;
	}
}

package backend;

import flixel.FlxG;
import flixel.FlxState;
import states.ModState;

/**
 * Redirecionamento de states (igual ao da Codename Engine).
 *
 * O mod cria `data/config/states.json` dizendo qual script `data/states/<nome>.hx`
 * deve abrir no lugar de um state nativo:
 *
 *   { "MainMenuState": "meuMenu", "TitleState": "meuTitulo" }
 *
 * As chaves aceitam o nome da classe ou o apelido (MainMenuState / mainmenu / menu).
 * Se o script alvo nao existir, o state nativo abre normalmente.
 * O state que ja e o alvo do redirecionamento pode abrir o nativo (evita loop infinito).
 */
class StateRedirect {
	static var aliases:Map<String, String> = ["menu" => "mainmenu", "mods" => "modselect", "story" => "comingsoon"];

	public static function norm(n:String):String {
		var s = n.toLowerCase();
		var i = s.lastIndexOf(".");
		if (i >= 0)
			s = s.substr(i + 1);
		if (s.length > 5 && StringTools.endsWith(s, "state"))
			s = s.substr(0, s.length - 5);
		return aliases.exists(s) ? aliases.get(s) : s;
	}

	public static function target(cls:String):String {
		var cfg:Dynamic = Paths.json("data/config/states.json");
		if (cfg == null)
			return null;
		var key = norm(cls);
		for (f in Reflect.fields(cfg)) {
			if (norm(f) != key)
				continue;
			var v:Dynamic = Reflect.field(cfg, f);
			if (Std.isOfType(v, String) && v != "")
				return v;
		}
		return null;
	}

	public static function resolve(next:FlxState):FlxState {
		if (next == null || Std.isOfType(next, ModState))
			return next;
		var t = target(Type.getClassName(Type.getClass(next)));
		if (t == null)
			return next;
		var cur = FlxG.state;
		if (Std.isOfType(cur, ModState) && cast(cur, ModState).stateName == t)
			return next;
		if (!Paths.exists("data/states/" + t + ".hx")) {
			trace('[StateRedirect] script data/states/$t.hx nao encontrado, usando o state nativo');
			return next;
		}
		return new ModState(t);
	}
}

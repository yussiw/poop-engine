package scripting;

import backend.Paths;
class StateScript {
	public var scripts:Array<Script> = [];
	public function new(state:Dynamic, name:String, ?extra:Map<String, Dynamic>) {
		var keys:Array<String> = ["data/states/global.hx", 'data/states/$name.hx'];
		// estilo Codename: data/states/<NomeDaClasse>.hx (ex.: MainMenuState.hx)
		var cls = Type.getClassName(Type.getClass(state));
		cls = cls.substr(cls.lastIndexOf(".") + 1);
		if (cls != "ModState" && cls != "ModSubState")
			keys.push('data/states/$cls.hx');
		for (k in Paths.list('data/states/$name', "hx"))
			keys.push(k);
		var seen:Map<String, Bool> = new Map();
		for (k in keys) {
			if (seen.exists(k))
				continue;
			seen.set(k, true);
			var code = Paths.getText(k);
			if (code == null)
				continue;
			var e:Map<String, Dynamic> = extra == null ? new Map() : extra.copy();
			e.set("stateName", name);
			scripts.push(new Script(code, k, state, e));
		}
	}

	// onCreate -> create, onCreatePost -> postCreate, etc. (nomes da Codename Engine)
	static function codenameName(fn:String):String
		return switch (fn) {
			case "onCreate": "create";
			case "onCreatePost": "postCreate";
			case "onUpdate": "update";
			case "onUpdatePost": "postUpdate";
			case "onStepHit": "stepHit";
			case "onBeatHit": "beatHit";
			case "onDestroy": "destroy";
			default: null;
		}

	public function call(fn:String, ?args:Array<Dynamic>):Bool {
		var c = Script.callAll(scripts, fn, args);
		var alt = codenameName(fn);
		if (alt != null && Script.callAll(scripts, alt, args))
			c = true;
		return c;
	}
	public function has(fn:String):Bool {
		for (s in scripts)
			if (s.exists(fn))
				return true;
		return false;
	}
}

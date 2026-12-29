package states;

import backend.Paths;
import flixel.FlxG;

/**
 * Cutscene por dados: songs/<id>/cutscene.json
 * {"steps": [{"do": "camera", "target": "dad", "time": 1}, ...]}
 * Passos: wait, camera, anim, sound, call. "time" (segundos) segura o proximo passo.
 */
class Cutscene {
	var steps:Array<Dynamic>;
	var game:PlayState;
	var index:Int = 0;
	var timer:Float = 0;
	var age:Float = 0;

	public static function load(id:String, game:PlayState):Cutscene {
		var data:Dynamic = Paths.json('songs/$id/cutscene.json');
		if (data == null || data.steps == null)
			return null;
		var c = new Cutscene();
		c.steps = data.steps;
		c.game = game;
		return c;
	}

	function new() {}

	/** true quando acabou ou foi pulada. */
	public function update(elapsed:Float, skip:Bool):Bool {
		age += elapsed;
		if (skip && age > 0.5)
			return true;
		timer -= elapsed;
		while (timer <= 0) {
			if (index >= steps.length)
				return true;
			run(steps[index++]);
		}
		return false;
	}

	function run(s:Dynamic):Void {
		timer = s.time != null ? s.time : 0;
		switch (Std.string(Reflect.field(s, "do"))) {
			case "camera":
				game.cutsceneCamera(s.target);
			case "anim":
				game.cutsceneAnim(s.target, s.name);
			case "sound":
				var snd = Paths.sfx(s.name);
				if (snd != null)
					FlxG.sound.play(snd);
			case "video":
				game.playVideo(s.name);
				// segura os proximos passos ate o video abrir
				timer = 0.001;
			case "call":
				game.callScript(s.name, s.args);
			default:
		}
	}
}

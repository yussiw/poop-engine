package states;

import backend.Lang;

import backend.Conductor;
import backend.Controls;
import backend.Paths;
import scripting.StateScript;

import flixel.FlxG;
import flixel.FlxState;
import flixel.text.FlxText;
import flixel.util.FlxColor;

/**
 * State 100% de script (igual ao ModState da Codename Engine).
 * Carrega `data/states/<nome>.hx` do mod. Abra com:
 *   switchState("nome")            // dentro de scripts
 *   FlxG.switchState(new ModState("nome", dados))
 *
 * Callbacks (os dois estilos funcionam): create/onCreate, postCreate/onCreatePost,
 * update/onUpdate, postUpdate/onUpdatePost, stepHit/onStepHit, beatHit/onBeatHit, destroy/onDestroy.
 * Variaveis do script: `data` (dados passados) e `stateName`.
 */
class ModState extends FlxState {
	// FlxG.resetState() recria o state sem argumentos: reaproveitamos os ultimos.
	static var lastName:String = null;
	static var lastData:Dynamic = null;

	public var stateName:String;
	public var data:Dynamic;
	public var curStep:Int = -1;
	public var curBeat:Int = -1;

	var scripts:StateScript;
	var missing:Bool = false;
	var beatInit:Bool = false;

	public function new(?name:String, ?data:Dynamic) {
		super();
		if (name == null) {
			name = lastName;
			data = lastData;
		} else {
			lastName = name;
			lastData = data;
		}
		this.stateName = name;
		this.data = data;
	}

	override function create():Void {
		super.create();
		scripts = new StateScript(this, stateName, ["data" => data]);
		if (scripts.scripts.length == 0) {
			missing = true;
			trace('[ModState] script nao encontrado: data/states/$stateName.hx');
			var t = new FlxText(0, 0, FlxG.width - 80, Lang.get("modstate.missing", "State not found. Tap or press back.") + '\n\ndata/states/$stateName.hx', 32);
			t.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, FlxTextAlign.CENTER);
			t.screenCenter();
			add(t);
			return;
		}
		scripts.call("onCreate");
		scripts.call("onCreatePost");
	}

	function tickBeats():Void {
		if (FlxG.sound.music == null || !FlxG.sound.music.playing)
			return;
		Conductor.songPosition = FlxG.sound.music.time;
		var s = Math.floor(Conductor.songPosition / Conductor.stepCrochet);
		if (!beatInit) {
			beatInit = true;
			curStep = s - 1;
		}
		if (s < curStep) // musica deu loop
			curStep = s - 1;
		while (curStep < s) {
			curStep++;
			scripts.call("onStepHit", [curStep]);
			if (curStep % 4 == 0) {
				curBeat = Std.int(curStep / 4);
				scripts.call("onBeatHit", [curBeat]);
			}
		}
	}

	override function update(elapsed:Float):Void {
		Controls.update();
		if (missing) {
			super.update(elapsed);
			if (Controls.back || Controls.tap || Controls.accept)
				TransitionSubState.go(new MainMenuState());
			return;
		}
		tickBeats();
		scripts.call("onUpdate", [elapsed]);
		super.update(elapsed);
		scripts.call("onUpdatePost", [elapsed]);
	}

	override function destroy():Void {
		if (scripts != null)
			scripts.call("onDestroy");
		super.destroy();
	}
}

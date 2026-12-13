package states;

import backend.Conductor;
import backend.Controls;
import scripting.StateScript;

import flixel.FlxG;
import flixel.FlxSubState;

/**
 * SubState 100% de script (igual ao ModSubState da Codename Engine).
 * Carrega `data/states/<nome>.hx` do mod. Abra com:
 *   openSubState(new ModSubState("nome", dados))
 * Use `close()` no script para fechar. Mesmos callbacks do ModState.
 */
class ModSubState extends FlxSubState {
	public var stateName:String;
	public var data:Dynamic;
	public var curStep:Int = -1;
	public var curBeat:Int = -1;

	var scripts:StateScript;
	var beatInit:Bool = false;

	public function new(name:String, ?data:Dynamic) {
		super();
		this.stateName = name;
		this.data = data;
	}

	override function create():Void {
		super.create();
		scripts = new StateScript(this, stateName, ["data" => data]);
		if (scripts.scripts.length == 0) {
			trace('[ModSubState] script nao encontrado: data/states/$stateName.hx');
			close();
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
		if (s < curStep)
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
		// se o state de baixo nao esta atualizando, quem le o input somos nos
		if (_parentState == null || !_parentState.persistentUpdate)
			Controls.update();
		if (scripts == null || scripts.scripts.length == 0) {
			super.update(elapsed);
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

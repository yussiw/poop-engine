package objects;

import objects.Note;

import backend.CharData;
import backend.Conductor;
import backend.Options;
import backend.Paths;
import scripting.ScriptedCharacter;

import animate.FlxAnimate;
import flixel.FlxSprite;
import flixel.util.FlxColor;
import haxe.Json;
using StringTools;

@:keep
class Character extends FlxAnimate {
	public static final SING_ANIMS:Array<String> = ["singLEFT", "singDOWN", "singUP", "singRIGHT"];
	public var id:String;
	public var isPlayer:Bool;
	public var holdTimer:Float = 0;
	public var singSteps:Float = 4;
	public var icon:String = "face";
	public var healthColor:FlxColor = FlxColor.RED;

	public static function create(x:Float, y:Float, id:String, isPlayer:Bool):Character {
		var data = CharData.load(id);
		var className:String = data != null && data.scriptClass != null ? Std.string(data.scriptClass) : id;
		if (ScriptedCharacter.listScriptClasses().indexOf(className) >= 0) {
			var scripted = ScriptedCharacter.scriptInit(className, x, y, id, isPlayer);
			if (scripted != null)
				return scripted;
		}
		return new Character(x, y, id, isPlayer);
	}

	var offs:Map<String, Array<Float>> = new Map();
	var idle:String = "idle";
	var swapSing:Bool = false;
	var hasLeftRight:Bool = false;
	var danceRight:Bool = false;

	public function new(x:Float, y:Float, id:String, isPlayer:Bool) {
		super(x, y);
		this.id = id;
		this.isPlayer = isPlayer;
		var d:Dynamic = CharData.load(id);
		if (d == null)
			d = CharData.load("bf");
		// "atlas": pasta de Texture Atlas do Animate (images/<atlas>/Animation.json).
		// Sem "atlas", usa o spritesheet Sparrow de "image".
		if (d.atlas != null) {
			var af = Paths.animate(d.atlas);
			if (af != null)
				frames = af;
		} else
			frames = Paths.sparrow(d.image);
		antialiasing = Options.antialiasing;
		if (d.scale != null) {
			scale.set(d.scale, d.scale);
			updateHitbox();
		}
		flipX = d.flipX == true;
		swapSing = d.swapSing == true;
		if (d.icon != null)
			icon = d.icon;
		if (d.idle != null)
			idle = d.idle;
		if (d.singSteps != null)
			singSteps = d.singSteps;
		healthColor = isPlayer ? 0xFF66FF33 : 0xFFFF0000;
		if (d.healthColor != null) {
			var c:Array<Int> = d.healthColor;
			healthColor = FlxColor.fromRGB(c[0], c[1], c[2]);
		}

		var anims:Array<Dynamic> = d.anims;
		for (a in anims) {
			var fps:Int = a.fps != null ? a.fps : 24;
			var loop:Bool = a.loop == true;
			if (isAnimate && a.label != null) {
				// animação pelo frame label da timeline principal do atlas
				if (a.indices != null)
					anim.addByFrameLabelIndices(a.name, a.label, a.indices, fps, loop);
				else
					anim.addByFrameLabel(a.name, a.label, fps, loop);
			} else if (isAnimate && a.symbol != null) {
				// animação por símbolo da biblioteca do atlas
				if (a.indices != null)
					anim.addBySymbolIndices(a.name, a.symbol, a.indices, fps, loop);
				else
					anim.addBySymbol(a.name, a.symbol, fps, loop);
			} else if (a.indices != null)
				animation.addByIndices(a.name, a.prefix, a.indices, "", fps, loop);
			else
				animation.addByPrefix(a.name, a.prefix, fps, loop);
			var o:Array<Float> = [0, 0];
			if (a.offsets != null)
				o = a.offsets;
			offs.set(a.name, o);
		}
		// danceLeft + danceRight (estilo GF): alterna a cada beat
		hasLeftRight = animation.exists("danceLeft") && animation.exists("danceRight");
		dance();
	}
	public function playAnim(name:String, force:Bool = true):Void {
		if (!animation.exists(name))
			return;
		animation.play(name, force);
		var o = offs.get(name);
		if (o != null)
			offset.set(o[0], o[1]);
	}

	public function dance():Void {
		if (hasLeftRight) {
			danceRight = !danceRight;
			playAnim(danceRight ? "danceRight" : "danceLeft");
		} else
			playAnim(idle);
	}

	public function danceIfIdle():Void {
		var n = animation.curAnim != null ? animation.curAnim.name : null;
		if (n == null || !n.startsWith("sing"))
			dance();
	}

	public function sing(lane:Int, miss:Bool = false):Void {
		lane = Note.dirOf(lane);
		if (swapSing && (lane == 0 || lane == 3))
			lane = 3 - lane;
		holdTimer = 0;
		playAnim(SING_ANIMS[lane] + (miss ? "miss" : ""));
	}

	override function update(elapsed:Float):Void {
		super.update(elapsed);
		var n = animation.curAnim != null ? animation.curAnim.name : null;
		if (n != null && n.startsWith("sing")) {
			holdTimer += elapsed;
			if (holdTimer >= Conductor.stepCrochet * 0.001 * singSteps) {
				dance();
				holdTimer = 0;
			}
		} else
			holdTimer = 0;
	}
}
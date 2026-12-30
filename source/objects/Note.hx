package objects;

import backend.Options;
import backend.Paths;

import flixel.FlxSprite;

@:keep
class Note extends FlxSprite {
	public var kind:String = "";
	public static final DIRS:Array<String> = ["left", "down", "up", "right"];
	public static final COLORS:Array<String> = ["purple", "blue", "green", "red"];
	public static var SCALE:Float = 0.7;
	public static var WIDTH:Float = 112;
	public static var keyCount:Int = 4;
	// direcao visual (0 esq, 1 baixo, 2 cima, 3 dir) de cada tecla, pra 1 a 9 teclas
	static final LAYOUTS:Array<Array<Int>> = [[2], [0, 3], [0, 2, 3], [0, 1, 2, 3], [0, 1, 2, 2, 3], [0, 2, 3, 0, 1, 3],
		[0, 2, 3, 2, 0, 1, 3], [0, 1, 2, 3, 0, 1, 2, 3], [0, 1, 2, 3, 2, 0, 1, 2, 3]];

	public static function setKeys(n:Int):Void {
		keyCount = n < 1 ? 1 : (n > 9 ? 9 : n);
		var f:Float = keyCount > 4 ? 4 / keyCount : 1;
		SCALE = 0.7 * f;
		WIDTH = 112 * f;
	}

	public static inline function dirOf(lane:Int):Int
		return LAYOUTS[keyCount - 1][lane % keyCount];
	public var strumTime:Float;
	public var lane:Int;
	public var mustPress:Bool;
	public var sustainLength:Float;
	public var wasHit:Bool = false;
	public var tooLate:Bool = false;
	public var held:Bool = false;
	public var ch:Int = -1;
	public var sustain:FlxSprite = null;
	public var tail:FlxSprite = null;

	// devolve uma nota usada ao estado inicial (pool do PlayState)
	public function reuse(strumTime:Float, sustainLength:Float, mustPress:Bool):Void {
		this.strumTime = strumTime;
		this.sustainLength = sustainLength;
		this.mustPress = mustPress;
		wasHit = tooLate = held = false;
		ch = -1;
		var parts:Array<FlxSprite> = [this, sustain, tail];
		for (s in parts) {
			if (s == null)
				continue;
			s.revive();
			s.setPosition(-1000, -1000);
			s.visible = true;
			s.color = 0xFFFFFFFF;
			s.angle = 0;
			s.flipX = s.flipY = false;
			s.clipRect = null;
			s.shader = null;
			s.antialiasing = Options.antialiasing;
			s.alpha = s == this ? 1 : 0.6;
			s.scale.set(SCALE, s == sustain ? 1 : SCALE);
			s.updateHitbox();
			s.animation.play(s.animation.name, true);
		}
	}

	public var skin:String = "default";

	public function setSkin(name:String):Void {
		if (name == skin)
			return;
		skin = name;
		var atlas = Paths.sparrow("game/notes/" + name);
		var c = COLORS[dirOf(lane)];
		frames = atlas;
		Paths.addAnim(this, "n", c + "0", 24, true);
		animation.play("n");
		scale.set(SCALE, SCALE);
		updateHitbox();
		if (sustain != null) {
			sustain.frames = atlas;
			Paths.addAnim(sustain, "p", c + " hold piece", 24, true);
			sustain.animation.play("p");
			sustain.scale.set(SCALE, 1);
			sustain.updateHitbox();
		}
		if (tail != null) {
			tail.frames = atlas;
			for (nm in [c + " hold end", c + " end hold", "pruple end hold"])
				if (!tail.animation.exists("t"))
					Paths.addAnim(tail, "t", nm + "0", 24, true);
			tail.animation.play("t");
			tail.scale.set(SCALE, SCALE);
			tail.updateHitbox();
		}
	}

	public function new(strumTime:Float, lane:Int, sustainLength:Float, mustPress:Bool) {
		super(-1000, -1000);
		this.strumTime = strumTime;
		this.lane = lane;
		this.sustainLength = sustainLength;
		this.mustPress = mustPress;
		frames = Paths.sparrow("game/notes/default");
		Paths.addAnim(this, "n", COLORS[dirOf(lane)] + "0", 24, true);
		animation.play("n");
		scale.set(SCALE, SCALE);
		updateHitbox();
		antialiasing = Options.antialiasing;

		if (sustainLength > 0) {
			sustain = new FlxSprite(-1000, -1000);
			sustain.frames = frames;
			Paths.addAnim(sustain, "p", COLORS[dirOf(lane)] + " hold piece", 24, true);
			sustain.animation.play("p");
			sustain.scale.x = SCALE;
			sustain.antialiasing = Options.antialiasing;
			sustain.alpha = 0.6;
			tail = new FlxSprite(-1000, -1000);
			tail.frames = frames;
			var c = COLORS[dirOf(lane)];
			for (nm in [c + " hold end", c + " end hold", "pruple end hold"])
				if (!tail.animation.exists("t"))
					Paths.addAnim(tail, "t", nm + "0", 24, true);
			if (tail.animation.exists("t")) {
				tail.animation.play("t");
				tail.scale.set(SCALE, SCALE);
				tail.updateHitbox();
				tail.antialiasing = Options.antialiasing;
				tail.alpha = 0.6;
			} else
				tail = null;
		}
	}
}

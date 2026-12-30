package objects;

import backend.Options;
import backend.Paths;

import flixel.FlxSprite;

@:keep
class Strum extends FlxSprite {
	public var lane:Int;
	public var resetTimer:Float = 0;
	public function new(x:Float, y:Float, lane:Int) {
		super(x, y);
		this.lane = lane;
		setSkin("default");
		antialiasing = Options.antialiasing;
	}

	public function setSkin(name:String):Void {
		frames = Paths.sparrow("game/notes/" + name);
		var d = Note.DIRS[Note.dirOf(lane)];
		Paths.addAnim(this, "static", "arrow" + d.toUpperCase() + "0", 24, false);
		Paths.addAnim(this, "press", d + " press", 24, false);
		Paths.addAnim(this, "confirm", d + " confirm", 24, false);
		scale.set(Note.SCALE, Note.SCALE);
		updateHitbox();
		play("static");
	}

	public function play(anim:String):Void {
		animation.play(anim, true);
		centerOffsets();
		centerOrigin();
	}

	override function update(elapsed:Float):Void {
		super.update(elapsed);
		if (resetTimer > 0) {
			resetTimer -= elapsed;
			if (resetTimer <= 0)
				play("static");
		}
	}
}

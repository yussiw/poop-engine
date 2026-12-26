package ui;

import backend.Options;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxGroup;
import flixel.math.FlxMath;
import flixel.util.FlxColor;
import states.editors.ChartEditorState;
import states.PlayState;

class TouchCursor extends FlxGroup {
	static inline var FADE:Float = 0.25;
	static var hooked:Bool = false;
	public static function init():Void {
		if (hooked)
			return;
		hooked = true;
		FlxG.signals.postStateSwitch.add(attach);
		if (FlxG.state != null)
			attach();
	}

	static function attach():Void {
		var st = FlxG.state;
		if (st == null || Std.isOfType(st, PlayState) || Std.isOfType(st, ChartEditorState))
			return;
		st.add(new TouchCursor());
	}

	static inline var SIZE:Int = 80;
	static inline var CORE:Float = 20;

	var cam:FlxCamera;
	var dot:FlxSprite;

	var down:Bool = false;
	var cx:Float = 0;
	var cy:Float = 0;
	var holdT:Float = 0;
	var activeId:Int = -1000;

	public function new() {
		super();
		cam = new FlxCamera();
		cam.bgColor = FlxColor.TRANSPARENT;
		FlxG.cameras.add(cam, false);

		// miolo macio + brilho em volta, sem borda (desenhado pixel a pixel)
		dot = new FlxSprite().makeGraphic(SIZE, SIZE, FlxColor.TRANSPARENT, true);
		var half = SIZE / 2;
		for (y in 0...SIZE)
			for (x in 0...SIZE) {
				var dx = x + 0.5 - half;
				var dy = y + 0.5 - half;
				var d = Math.sqrt(dx * dx + dy * dy);
				var core = Math.max(0, Math.min(1, CORE - d + 0.5));
				var glow = Math.max(0, 1 - d / half);
				var a = Std.int(255 * Math.min(1, core * 0.75 + glow * glow * 0.9));
				dot.pixels.setPixel32(x, y, (a << 24) | 0x9FD4FF);
			}
		dot.dirty = true;
		dot.scrollFactor.set();
		dot.cameras = [cam];
		dot.antialiasing = Options.antialiasing;
		dot.visible = false;
		add(dot);
	}

	override function update(elapsed:Float):Void {
		super.update(elapsed);
		if (!Options.touchCursor) {
			down = false;
			holdT = 0;
			dot.visible = false;
			return;
		}

		var found = false;
		var px:Float = 0;
		var py:Float = 0;
		var jr = false;
		for (t in FlxG.touches.list) {
			if (!(t.justPressed || t.pressed || t.justReleased))
				continue;
			if (!found || t.touchPointID == activeId) {
				found = true;
				px = t.screenX;
				py = t.screenY;
				jr = t.justReleased;
				activeId = t.touchPointID;
			}
		}
		#if !mobile
		if (!found) {
			var m = FlxG.mouse;
			if (m.justPressed || m.pressed || m.justReleased) {
				found = true;
				px = m.screenX;
				py = m.screenY;
				jr = m.justReleased;
			}
		}
		#end

		if (found) {
			if (!down)
				dot.scale.set(1.35, 1.35); // "pop" no começo do toque
			down = !jr;
			cx = px;
			cy = py;
			holdT = FADE;
		} else {
			down = false;
			holdT = Math.max(0, holdT - elapsed);
		}

		// apertado: encolhe até o normal; soltou: abre como uma onda e some
		var left = holdT / FADE;
		var target = down ? 1.0 : 1.6 - 0.6 * left;
		var k = down ? FlxMath.bound(elapsed * 18, 0, 1) : 1.0;
		dot.scale.x = dot.scale.y = FlxMath.lerp(dot.scale.x, target, k);
		dot.visible = down || holdT > 0;
		dot.alpha = down ? 1.0 : left;
		dot.setPosition(cx - SIZE / 2, cy - SIZE / 2);
	}
}


package backend;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.math.FlxPoint;

class Controls {
	public static inline var SWIPE_MIN:Float = 60;

	public static var justPressed:Array<Bool> = [false, false, false, false];
	public static var pressed:Array<Bool> = [false, false, false, false];
	public static var released:Array<Bool> = [false, false, false, false];
	public static var showHitbox:Bool = false;
	public static var keyCount:Int = 4;
	static final BINDS:Array<Array<String>> = [["SPACE"], ["F", "J"], ["F", "SPACE", "J"], [], ["D", "F", "SPACE", "J", "K"],
		["S", "D", "F", "J", "K", "L"], ["S", "D", "F", "SPACE", "J", "K", "L"], ["A", "S", "D", "F", "H", "J", "K", "L"],
		["A", "S", "D", "F", "SPACE", "H", "J", "K", "L"]];

	public static function setKeys(n:Int):Void {
		keyCount = n;
		justPressed = [for (i in 0...n) false];
		pressed = [for (i in 0...n) false];
		released = [for (i in 0...n) false];
		now = [for (i in 0...n) false];
		hit = [for (i in 0...n) false];
	}

	public static var tap:Bool = false;
	public static var tapX:Float = 0;
	public static var tapY:Float = 0;
	public static var next:Bool = false;
	public static var prev:Bool = false;
	public static var swipeRight:Bool = false;
	public static var swipeLeft:Bool = false;
	public static var back:Bool = false;
	public static var accept:Bool = false;
	static var starts:Map<Int, {x:Float, y:Float}> = new Map();
	static var neutralCam:FlxCamera;
	static var tmp:FlxPoint = FlxPoint.get();
	static function getNeutralCam():FlxCamera {
		if (neutralCam == null)
			neutralCam = new FlxCamera(0, 0, FlxG.width, FlxG.height, 1);
		return neutralCam;
	}
	static var now:Array<Bool> = [false, false, false, false];
	// toque novo neste frame, mesmo que a lane ja esteja segurada por outro dedo
	static var hit:Array<Bool> = [false, false, false, false];

	public static function update():Void {
		tap = next = prev = swipeRight = swipeLeft = back = accept = false;
		for (i in 0...keyCount)
			now[i] = hit[i] = false;
		for (t in FlxG.touches.list) {
			t.getScreenPosition(getNeutralCam(), tmp);
			pointer(t.touchPointID, tmp.x, tmp.y, t.justPressed, t.pressed, t.justReleased);
		}
		#if !mobile
		FlxG.mouse.getScreenPosition(getNeutralCam(), tmp);
		pointer(-1, tmp.x, tmp.y, FlxG.mouse.justPressed, FlxG.mouse.pressed, FlxG.mouse.justReleased);
		#end

		var k = FlxG.keys.pressed;
		if (keyCount == 4) {
			if (k.D || k.LEFT) now[0] = true;
			if (k.F || k.DOWN) now[1] = true;
			if (k.J || k.UP) now[2] = true;
			if (k.K || k.RIGHT) now[3] = true;
		} else {
			var binds = BINDS[keyCount - 1];
			for (i in 0...keyCount)
				if (FlxG.keys.anyPressed([flixel.input.keyboard.FlxKey.fromString(binds[i])]))
					now[i] = true;
		}
		var j = FlxG.keys.justPressed;
		if (j.DOWN) next = true;
		if (j.UP) prev = true;
		if (j.LEFT) swipeLeft = true;
		if (j.RIGHT) swipeRight = true;
		if (j.ENTER || j.SPACE)
			accept = true;

		#if FLX_GAMEPAD
		var gp = FlxG.gamepads.lastActive;
		if (gp != null) {
			if (keyCount == 4) {
			if (gp.pressed.DPAD_LEFT) now[0] = true;
			if (gp.pressed.DPAD_DOWN) now[1] = true;
			if (gp.pressed.DPAD_UP) now[2] = true;
			if (gp.pressed.DPAD_RIGHT) now[3] = true;
			}
			if (gp.justPressed.DPAD_DOWN) next = true;
			if (gp.justPressed.DPAD_UP) prev = true;
			if (gp.justPressed.DPAD_LEFT) swipeLeft = true;
			if (gp.justPressed.DPAD_RIGHT) swipeRight = true;
			if (gp.justPressed.A || gp.justPressed.START)
				accept = true;
			if (gp.justPressed.B) back = true;
		}
		#end

		if (FlxG.keys.justPressed.ESCAPE)
			back = true;
		#if android
		if (FlxG.android.justReleased.BACK)
			back = true;
		#end

		for (i in 0...keyCount) {
			justPressed[i] = hit[i] || (now[i] && !pressed[i]);
			released[i] = !now[i] && pressed[i];
			pressed[i] = now[i];
		}
	}

	public static inline function inPauseZone(x:Float, y:Float):Bool
		return x > FlxG.width - 90 && y < 80;
	static function pointer(id:Int, x:Float, y:Float, jp:Bool, p:Bool, jr:Bool):Void {
		if (jp)
			starts.set(id, {x: x, y: y});
		// toque que comecou e terminou entre dois frames so aparece como "soltou"
		var quick = jr && !starts.exists(id) && id >= 0;
		if ((p || quick) && !inPauseZone(x, y)) {
			var lane = Std.int(Math.max(0, Math.min(keyCount - 1, Math.floor(x / (FlxG.width / keyCount)))));
			now[lane] = true;
			if (jp || quick)
				hit[lane] = true;
		}
		if (jr && starts.exists(id)) {
			var s = starts.get(id);
			starts.remove(id);
			var dx = x - s.x;
			var dy = y - s.y;
			if (Math.sqrt(dx * dx + dy * dy) < SWIPE_MIN) {
				tap = true;
				tapX = x;
				tapY = y;
			} else if (Math.abs(dx) > Math.abs(dy)) {
				if (dx > 0)
					swipeRight = true;
				else
					swipeLeft = true;
			} else if (dy < 0)
				next = true;
			else
				prev = true;
		}
	}
}
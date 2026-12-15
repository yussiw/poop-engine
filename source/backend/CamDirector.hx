package backend;

import flixel.FlxCamera;
import flixel.math.FlxMath;
import flixel.tweens.FlxEase;

typedef CamTween = {t:Float, d:Float, x:Float, y:Float, ease:String, dir:String};

// Câmera livre: segue os eventos Camera Movement / Camera Position, no tempo da música.
class CamDirector {
	public var active:Bool = false;
	public var x:Float = 0;
	public var y:Float = 0;
	// tempo (ms) do último evento de câmera livre; usado pra devolver a câmera pra seção
	public var lastT:Float = -1e9;

	var move:CamTween;
	var zoom:{t:Float, d:Float, from:Float, to:Float, ease:String, dir:String, hud:Bool};

	public function new() {}

	public static function ease(name:String, dir:String, t:Float):Float {
		if (name == "linear" || name == "CLASSIC" || t <= 0 || t >= 1)
			return t;
		if (dir == "Out")
			return 1 - curveIn(name, 1 - t);
		if (dir == "InOut")
			return t < 0.5 ? curveIn(name, t * 2) / 2 : 1 - curveIn(name, (1 - t) * 2) / 2;
		return curveIn(name, t);
	}

	static function curveIn(name:String, t:Float):Float {
		return switch (name) {
			case "quad": FlxEase.quadIn(t);
			case "cube": FlxEase.cubeIn(t);
			case "quart": FlxEase.quartIn(t);
			case "quint": FlxEase.quintIn(t);
			case "sine": FlxEase.sineIn(t);
			case "expo": FlxEase.expoIn(t);
			case "circ": FlxEase.circIn(t);
			case "back": FlxEase.backIn(t);
			case "elastic": FlxEase.elasticIn(t);
			case "bounce": FlxEase.bounceIn(t);
			default: t;
		}
	}

	public function goTo(cam:FlxCamera, tx:Float, ty:Float, smooth:Bool, steps:Float, name:String, dir:String, time:Float):Void {
		move = null;
		active = true;
		lastT = time;
		x = tx;
		y = ty;
		if (!smooth || (name != "CLASSIC" && steps <= 0)) {
			cam.scroll.set(tx - cam.width / 2, ty - cam.height / 2);
		} else if (name != "CLASSIC")
			move = {t: time, d: steps * Conductor.stepCrochet, x: cam.scroll.x, y: cam.scroll.y, ease: name, dir: dir};
	}

	/** Solta a câmera livre: quem controla de novo é o mustHitSection / camFollow (e os scripts). */
	public function release():Void {
		active = false;
		move = null;
	}

	public function zoomTo(from:Float, to:Float, steps:Float, name:String, dir:String, time:Float, hud:Bool):Void
		zoom = {t: time, d: steps * Conductor.stepCrochet, from: from, to: to, ease: name, dir: dir, hud: hud};

	public function stopZoom():Void
		zoom = null;

	// devolve o zoom atual do tween (ou null se não houver)
	public function updateZoom(now:Float):Null<{z:Float, hud:Bool}> {
		if (zoom == null)
			return null;
		var t = zoom.d <= 0 ? 1.0 : FlxMath.bound((now - zoom.t) / zoom.d, 0, 1);
		var out = {z: zoom.from + (zoom.to - zoom.from) * ease(zoom.ease, zoom.dir, t), hud: zoom.hud};
		if (t >= 1)
			zoom = null;
		return out;
	}

	public function updateScroll(cam:FlxCamera, now:Float, elapsed:Float):Void {
		if (!active)
			return;
		var gx = x - cam.width / 2;
		var gy = y - cam.height / 2;
		if (move != null) {
			var t = FlxMath.bound((now - move.t) / move.d, 0, 1);
			var k = ease(move.ease, move.dir, t);
			cam.scroll.set(move.x + (gx - move.x) * k, move.y + (gy - move.y) * k);
			if (t >= 1)
				move = null;
		} else {
			var f = 1 - Math.pow(0.96, elapsed * 60);
			cam.scroll.x += (gx - cam.scroll.x) * f;
			cam.scroll.y += (gy - cam.scroll.y) * f;
		}
	}
}

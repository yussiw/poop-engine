package states;

import backend.Controls;
import backend.Lang;
import backend.Paths;
import objects.Character;

import flixel.FlxG;
import flixel.FlxObject;
import flixel.FlxSubState;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;

class GameOverSubState extends FlxSubState {
	var dead:Character;
	var camFollow:FlxObject;
	var confirmed:Bool = false;
	var lock:Float = 0.6;
	static var deaths:Int = 0;
	public function new(x:Float, y:Float, camFollow:FlxObject) {
		super();
		this.camFollow = camFollow;
		dead = Character.create(x, y, "bf-dead", true);
		add(dead);
	}

	override function create():Void {
		super.create();
		FlxG.sound.play(Paths.sfx("gameOverSFX"));
		// easter egg: frase aleatoria; a cada 10 mortes na sessao, uma especial
		deaths++;
		var quip = deaths % 10 == 0 ? StringTools.replace(Lang.get("egg.go.many", ""), "{n}", Std.string(deaths)) : Lang.get("egg.go." + FlxG.random.int(1, 8), "");
		if (quip != "") {
			var qt = new FlxText(0, 40, FlxG.width, quip, 28);
			qt.setFormat(Paths.font("vcr.ttf"), 28, FlxColor.WHITE, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			qt.scrollFactor.set(0, 0);
			add(qt);
		}
		FlxG.camera.follow(camFollow, LOCKON, 0.01);
	}
	override function update(elapsed:Float):Void {
		Controls.update();
		super.update(elapsed);
		var a = dead.animation.curAnim;
		if (a != null && a.name == "firstDeath" && a.finished)
			dead.playAnim("deathLoop");
		if (lock > 0) {
			lock -= elapsed;
			return;
		}
		if (confirmed)
			return;
		if (Controls.tap || Controls.accept) {
			confirmed = true;
			dead.playAnim("deathConfirm");
			FlxG.sound.play(Paths.sfx("gameOverEnd"));
			new FlxTimer().start(0.7, function(_) {
				FlxG.camera.fade(FlxColor.BLACK, 2, false, function() FlxG.resetState());
			});
		} else if (Controls.swipeRight || Controls.back)
			TransitionSubState.go(PlayState.exitState());
	}
}

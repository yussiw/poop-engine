package states;

import backend.Controls;
import backend.Lang;
import backend.Paths;
import objects.Character;

import flixel.FlxG;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.FlxSubState;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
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
		// easter egg: 1 chance em 100 de uma tela de morte estilo "WASTED" (som em assets/sounds/wasted.ogg)
		var wasted = FlxG.random.bool(1);
		FlxG.sound.play(Paths.sfx(wasted ? "wasted" : "gameOverSFX"));
		// easter egg: frase aleatoria; a cada 10 mortes na sessao, uma especial
		deaths++;
		var quip = deaths % 10 == 0 ? StringTools.replace(Lang.get("egg.go.many", ""), "{n}", Std.string(deaths)) : Lang.get("egg.go." + FlxG.random.int(1, 8), "");
		if (wasted)
			showWasted();
		else if (quip != "") {
			var qt = new FlxText(0, 40, FlxG.width, quip, 28);
			qt.setFormat(Paths.font("vcr.ttf"), 28, FlxColor.WHITE, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			qt.scrollFactor.set(0, 0);
			add(qt);
		}
		FlxG.camera.follow(camFollow, LOCKON, 0.01);
	}
	function showWasted():Void {
		// margem extra porque a camera do jogo pode estar com zoom
		var shade = new FlxSprite(-400, -400).makeGraphic(FlxG.width + 800, FlxG.height + 800, FlxColor.fromRGB(0, 0, 0, 130));
		shade.scrollFactor.set(0, 0);
		add(shade);
		var bar = new FlxSprite(-400, FlxG.height * 0.4).makeGraphic(FlxG.width + 800, 130, FlxColor.fromRGB(0, 0, 0, 180));
		bar.scrollFactor.set(0, 0);
		add(bar);
		var wt = new FlxText(0, FlxG.height * 0.4 + 25, FlxG.width, Lang.get("egg.go.wasted", "WASTED"), 80);
		wt.setFormat(Paths.font("vcr.ttf"), 80, 0xFFC8201E, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		wt.scrollFactor.set(0, 0);
		add(wt);
		for (o in [shade, bar, wt])
			o.alpha = 0;
		FlxTween.tween(shade, {alpha: 1}, 0.6);
		FlxTween.tween(bar, {alpha: 1}, 0.6, {startDelay: 0.3});
		FlxTween.tween(wt, {alpha: 1}, 0.6, {startDelay: 0.6});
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

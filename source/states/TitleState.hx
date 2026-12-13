package states;

import backend.Conductor;
import backend.Controls;
import backend.Options;
import backend.Paths;
import backend.StateRedirect;
import objects.Alphabet;
import scripting.StateScript;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.group.FlxGroup;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.math.FlxMath;
import flixel.tweens.FlxEase;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;

/**
 * Tela de titulo no estilo da Kade Engine:
 * intro com textos no beat -> flash -> logo + GF + "Press Enter" -> MainMenuState.
 *
 * Os assets ficam em assets/images/title/ (mods podem sobrescrever).
 * O gfDanceTitle.json (formato Psych) controla posicoes, bpm e animacao da GF.
 */
class TitleState extends FlxState {
	// A intro so toca uma vez; voltando do menu principal ela e pulada (igual a Kade).
	static var initialized:Bool = false;

	public var logo:FlxSprite;
	public var gf:FlxSprite;
	public var titleText:FlxSprite;
	public var ngSpr:FlxSprite;
	public var bg:FlxSprite;
	public var credGroup:FlxGroup;
	public var textGroup:FlxTypedGroup<Alphabet>;

	public var curBeat:Int = -1;
	public var skippedIntro:Bool = false;
	public var transitioning:Bool = false;

	var danceLeft:Bool = false;
	var beatInit:Bool = false;
	var gfIdle:Bool = false;
	var pulseTimer:Float = 0;
	var wacky:Array<String> = ["", ""];
	var scripts:StateScript;

	static inline var TITLE_DIR:String = "title/";

	override function create():Void {
		super.create();
		// primeiro state do jogo: o redirecionamento do mod (data/config/states.json) tem que ser checado aqui
		var redirect = StateRedirect.resolve(this);
		if (redirect != this) {
			FlxG.switchState(redirect);
			return;
		}
		scripts = new StateScript(this, "title");
		scripts.call("onCreate");

		var cfg:Dynamic = Paths.json("images/title/gfDanceTitle.json");
		var bpm:Float = num(cfg, "bpm", 102);
		var logoX = num(cfg, "titlex", -150);
		var logoY = num(cfg, "titley", -100);
		var startX = num(cfg, "startx", 100);
		var startY = num(cfg, "starty", FlxG.height * 0.8);
		var gfX = num(cfg, "gfx", FlxG.width * 0.4);
		var gfY = num(cfg, "gfy", FlxG.height * 0.07);
		var bgName:String = Reflect.hasField(cfg == null ? {} : cfg, "backgroundSprite") ? cfg.backgroundSprite : "";
		var gfAnim:String = Reflect.hasField(cfg == null ? {} : cfg, "animation") ? cfg.animation : "gfDance";
		gfIdle = cfg != null && Reflect.hasField(cfg, "idle") && cfg.idle == true;

		Conductor.setBpm(bpm);
		wacky = pickIntroLine();

		// musica: so reinicia se nao estiver tocando (voltando do menu ela continua)
		if (FlxG.sound.music == null || !FlxG.sound.music.playing) {
			FlxG.sound.playMusic(Paths.music("freakyMenu"), 0);
			if (FlxG.sound.music != null)
				FlxG.sound.music.fadeIn(4, 0, 0.7);
		}

		if (bgName != null && bgName != "") {
			bg = new FlxSprite(0, 0, Paths.image(bgName));
			bg.antialiasing = Options.antialiasing;
			add(bg);
		}

		logo = new FlxSprite(logoX, logoY);
		logo.frames = Paths.sparrow(TITLE_DIR + "logoBumpin");
		logo.antialiasing = Options.antialiasing;
		logo.animation.addByPrefix("bump", "logo bumpin", 24, false);
		logo.animation.play("bump");
		logo.updateHitbox();

		gf = new FlxSprite(gfX, gfY);
		gf.frames = Paths.sparrow(TITLE_DIR + "gfDanceTitle");
		gf.antialiasing = Options.antialiasing;
		if (gfIdle) {
			gf.animation.addByPrefix("idle", gfAnim, 24, true);
			gf.animation.play("idle");
		} else {
			var left:Array<Int> = ints(cfg, "dance_left", [30, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14]);
			var right:Array<Int> = ints(cfg, "dance_right", [15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29]);
			gf.animation.addByIndices("danceLeft", gfAnim, left, "", 24, false);
			gf.animation.addByIndices("danceRight", gfAnim, right, "", 24, false);
			gf.animation.play("danceRight");
		}

		titleText = new FlxSprite(startX, startY);
		titleText.frames = Paths.sparrow(TITLE_DIR + "titleEnter");
		titleText.antialiasing = Options.antialiasing;
		titleText.animation.addByPrefix("idle", "ENTER IDLE", 24, true);
		titleText.animation.addByPrefix("press", "ENTER PRESSED", 24, true);
		titleText.animation.play("idle");
		titleText.updateHitbox();

		add(gf);
		add(logo);
		add(titleText);

		// capa preta com os textos da intro (removida no skipIntro)
		credGroup = new FlxGroup();
		var black = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		credGroup.add(black);
		textGroup = new FlxTypedGroup<Alphabet>();
		credGroup.add(textGroup);
		add(credGroup);

		ngSpr = new FlxSprite(0, FlxG.height * 0.52, Paths.image(TITLE_DIR + "newgrounds_logo"));
		ngSpr.visible = false;
		ngSpr.setGraphicSize(Std.int(ngSpr.width * 0.8));
		ngSpr.updateHitbox();
		ngSpr.screenCenter(X);
		ngSpr.antialiasing = Options.antialiasing;
		add(ngSpr);

		if (initialized)
			skipIntro(false);
		else
			initialized = true;

		scripts.call("onCreatePost");
	}

	// ---- helpers de config ----
	static function num(cfg:Dynamic, key:String, def:Float):Float {
		if (cfg != null && Reflect.hasField(cfg, key)) {
			var v:Dynamic = Reflect.field(cfg, key);
			if (v != null)
				return Std.parseFloat(Std.string(v));
		}
		return def;
	}

	static function ints(cfg:Dynamic, key:String, def:Array<Int>):Array<Int> {
		if (cfg != null && Reflect.hasField(cfg, key)) {
			var v:Dynamic = Reflect.field(cfg, key);
			if (Std.isOfType(v, Array))
				return cast v;
		}
		return def;
	}

	// ---- texto da intro (data/introText.txt, linhas "parte1--parte2") ----
	function pickIntroLine():Array<String> {
		var pool:Array<Array<String>> = [];
		var raw = Paths.getText("data/introText.txt");
		if (raw != null)
			for (line in raw.split("\n")) {
				var l = StringTools.trim(line);
				if (l == "")
					continue;
				var p = l.split("--");
				if (p.length >= 2)
					pool.push([StringTools.trim(p[0]), StringTools.trim(p[1])]);
			}
		if (pool.length == 0)
			return ["poop engine", "is cool"];
		return FlxG.random.getObject(pool);
	}

	public function createCoolText(lines:Array<String>):Void {
		for (i in 0...lines.length) {
			var t = new Alphabet(0, 0, lines[i]);
			t.screenCenter(X);
			t.y += i * 60 + 200;
			credGroup.add(t);
			textGroup.add(t);
		}
	}

	public function addMoreText(line:String):Void {
		var t = new Alphabet(0, textGroup.length * 60 + 200, line);
		t.screenCenter(X);
		credGroup.add(t);
		textGroup.add(t);
	}

	public function deleteCoolText():Void {
		while (textGroup.members.length > 0) {
			var t = textGroup.members[0];
			credGroup.remove(t, true);
			textGroup.remove(t, true);
			t.destroy();
		}
	}

	// ---- loop ----
	override function update(elapsed:Float):Void {
		if (scripts == null) { // redirecionado pra outro state, nada a atualizar
			super.update(elapsed);
			return;
		}
		Controls.update();

		// beats a partir da posicao da musica
		if (FlxG.sound.music != null && FlxG.sound.music.playing) {
			Conductor.songPosition = FlxG.sound.music.time;
			var b = Math.floor(Conductor.songPosition / Conductor.crochet);
			if (!beatInit) {
				beatInit = true;
				curBeat = b - 1;
			}
			if (b < curBeat) // musica deu loop
				curBeat = b - 1;
			while (curBeat < b) {
				curBeat++;
				beatHit();
			}
		}

		super.update(elapsed);
		scripts.call("onUpdate", [elapsed]);

		if (skippedIntro && !transitioning)
			pulse(elapsed);
		if (transitioning)
			return;

		#if android
		// na tela de titulo o voltar fecha o jogo (o Main bloqueia o comportamento padrao)
		if (Controls.back) {
			lime.system.System.exit(0);
			return;
		}
		#end

		if (Controls.accept || Controls.tap) {
			if (!skippedIntro)
				skipIntro();
			else
				enter();
		}
	}

	// "Press Enter" pulsando entre azul e ciano (igual aos assets originais)
	function pulse(elapsed:Float):Void {
		pulseTimer += elapsed;
		if (pulseTimer >= 2)
			pulseTimer = 0;
		var e = FlxEase.quadInOut(pulseTimer <= 1 ? pulseTimer : 2 - pulseTimer);
		titleText.color = FlxColor.interpolate(0xFF3333CC, 0xFF33FFFF, e);
		titleText.alpha = FlxMath.lerp(0.64, 1, e);
	}

	public function beatHit():Void {
		logo.animation.play("bump", true);
		if (!gfIdle) {
			danceLeft = !danceLeft;
			gf.animation.play(danceLeft ? "danceRight" : "danceLeft", true);
		}
		scripts.call("onBeatHit", [curBeat]);

		if (skippedIntro)
			return;
		switch (curBeat) {
			case 1:
				createCoolText(["ninjamuffin99", "phantomArcade", "kawaisprite", "evilsk8er"]);
			case 3:
				addMoreText("present");
			case 4:
				deleteCoolText();
			case 5:
				createCoolText(["In association", "with"]);
			case 7:
				addMoreText("newgrounds");
				ngSpr.visible = true;
			case 8:
				deleteCoolText();
				ngSpr.visible = false;
			case 9:
				createCoolText([wacky[0]]);
			case 11:
				addMoreText(wacky[1]);
			case 12:
				deleteCoolText();
			case 13:
				addMoreText("Friday");
			case 14:
				addMoreText("Night");
			case 15:
				addMoreText("Funkin");
			case 16:
				skipIntro();
		}
	}

	public function skipIntro(flash:Bool = true):Void {
		if (skippedIntro)
			return;
		skippedIntro = true;
		remove(ngSpr);
		remove(credGroup);
		if (flash && Options.flashing)
			FlxG.camera.flash(FlxColor.WHITE, 4);
		scripts.call("onSkipIntro");
	}

	function enter():Void {
		if (scripts.call("onEnter"))
			return;
		transitioning = true;
		titleText.animation.play("press");
		titleText.color = FlxColor.WHITE;
		titleText.alpha = 1;
		if (Options.flashing)
			FlxG.camera.flash(FlxColor.WHITE, 1);
		FlxG.sound.play(Paths.sfx("menu/confirm"), 0.7);
		new FlxTimer().start(2, function(_) TransitionSubState.go(new MainMenuState()));
	}

	override function destroy():Void {
		if (scripts != null)
			scripts.call("onDestroy");
		super.destroy();
	}
}

package states;

import backend.CamDirector;
import backend.Conductor;
import backend.Controls;
import backend.Highscore;
import backend.Lang;
import backend.Options;
import backend.Paths;
import backend.Shaders;
import backend.StagePoint;
import backend.Song;
import backend.SongEvents;
import objects.Character;
import objects.HealthIcon;
import objects.Note;
import objects.NoteSplash;
import objects.Strum;
import scripting.LuaScript;
import scripting.Script;

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.util.FlxStringUtil;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.math.FlxMath;
import flixel.sound.FlxSound;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxTimer;
import flixel.ui.FlxBar;
import flixel.util.FlxColor;

typedef NoteData = {t:Float, d:Int, sus:Float, p:Bool, ch:Int, ?kind:String};

@:keep
class PlayState extends FlxState {
	public static var songId:String = "tutorial";
	public static var difficulty:String = "normal";
	public static var instance:PlayState;

	// Story Mode: playlist da semana, id da semana e pontuação acumulada
	public static var isStoryMode:Bool = false;
	public static var storyPlaylist:Array<String> = [];
	public static var storyWeek:String = "";
	public static var campaignScore:Int = 0;

	// pra onde voltar ao sair da música (pausa, game over, fim)
	public static function exitState():flixel.FlxState
		return isStoryMode ? new StoryMenuState() : new FreeplayState();

	public var camHUD:FlxCamera;
	public var chart:Dynamic;
	public var speed:Float = 2;
	var fixedSpeed:Float = Math.NaN;
	public var bf:Character;
	public var dad:Character;
	public var chars:Array<Character> = [];
	public var health:Float = 1;
	// regras: mude por script no onCreate (ex.: game.keyCount = 6;)
	public var keyCount:Int = 4;
	public var useDefaultHud:Bool = true;
	public var sickWindow:Float = 45;
	public var goodWindow:Float = 90;
	public var badWindow:Float = 135;
	public var hitWindow:Float = 160;
	public var sickScore:Int = 350;
	public var goodScore:Int = 200;
	public var badScore:Int = 100;
	public var shitScore:Int = 50;
	public var sickHealth:Float = 0.04;
	public var goodHealth:Float = 0.02;
	public var badHealth:Float = 0;
	public var shitHealth:Float = -0.03;
	public var missDamage:Float = 0.0475;
	public var ghostDamage:Float = 0.04;
	public var hurtDamage:Float = 0.2;
	public var holdHeal:Float = 0.05;
	public var score:Int = 0;
	public var combo:Int = 0;
	public var misses:Int = 0;
	public var songName:String = "";
	public var inst:FlxSound;
	public var voices:FlxSound;
	public var notes:FlxTypedGroup<Note>;
	public var sustains:FlxTypedGroup<FlxSprite>;
	public var splashes:FlxTypedGroup<NoteSplash>;

	public var downscroll:Bool = false;
	public var playerStrums:Array<Strum> = [];
	public var oppStrums:Array<Strum> = [];

	var hits:Float = 0;
	var total:Int = 0;
	var unspawn:Array<NoteData> = [];

	var unspawnIdx:Int = 0;

	var popups:FlxTypedGroup<FlxSprite>;
	var killList:Array<Note> = [];
	var covers:Array<FlxSprite> = [];
	var coverOn:Array<Bool> = [for (i in 0...8) false];
	// notas usadas, separadas por pista e por ter hold ou nao
	var notePool:Array<Array<Note>> = [for (i in 0...36) []];
	var hitbox:Array<FlxSprite> = [];
	var camTop:FlxCamera;

	public var healthBar:FlxBar;
	public var healthBarBG:FlxSprite;
	public var iconP1:FlxSprite;
	public var iconP2:FlxSprite;
	public var scoreTxt:FlxText;
	public var accuracy:Float = 0;
	var camFollow:FlxObject;
	public var defaultZoom:Float = 0.9;
	var camSlot:Int = -1;
	var evList:Array<SongEv> = [];
	var camDir:CamDirector = new CamDirector();
	var camEvIdx:Int = 0;
	var camList:Array<SongEv> = [];
	var hudZoom:Float = 1;
	var stageZoom:Float = 0.9;
	var gfPoint:Array<Float> = [0, 0];
	var evIdx:Int = 0;
	var bpmStep:Float = 0;
	var bpmTime:Float = 0;
	var zoomTw:FlxTween;
	var started:Bool = false;
	// atraso do audio em ms (positivo = o som chega depois)
	var offset:Float = 0;
	var botplay:Bool = false;
	var practice:Bool = false;
	var cutscene:Cutscene;
	var playerSkin:String = "default";
	var oppSkin:String = "default";
	// pra cutscene nao repetir ao reiniciar a mesma musica
	static var cutsceneSeen:String = null;
	var dead:Bool = false;
	var lastTime:Float = -1;
	var curStep:Int = -9999;
	public var scripts:Array<Script> = [];
	var pxMs:Float = 0.9;

	override function create():Void {
		super.create();
		instance = this;
		downscroll = Options.downscroll;
		offset = Std.parseFloat(Std.string(Options.get("songOffset")));
		if (Math.isNaN(offset))
			offset = 0;
		botplay = Options.get("botplay") == true;
		practice = Options.get("practice") == true;
		if (FlxG.sound.music != null)
			FlxG.sound.music.stop();
		var diffs = Song.difficulties(songId);
		if (diffs.indexOf(difficulty) < 0)
			difficulty = diffs.indexOf("normal") >= 0 ? "normal" : diffs[0];
		chart = Song.chart(songId, difficulty);
		songName = Std.string(chart.song);
		speed = chart.speed != null ? chart.speed : 2;
		// opcao "velocidade das notas": numero fixo no lugar da velocidade do chart
		fixedSpeed = Std.parseFloat(Std.string(Options.get("scrollSpeed")));
		if (!Math.isNaN(fixedSpeed))
			speed = fixedSpeed;
		pxMs = 0.45 * speed;
		Conductor.setBpm(chart.bpm);
		Conductor.songPosition = -Conductor.crochet * 4;

		camHUD = new FlxCamera();
		camHUD.bgColor = FlxColor.TRANSPARENT;
		FlxG.cameras.add(camHUD, false);

		loadScripts();
		callScript("onCreate");
		// teclas: o script manda; senao vale o campo "keys" do chart
		if (keyCount == 4 && chart.keys != null)
			keyCount = Std.int(chart.keys);
		Note.setKeys(keyCount);
		keyCount = Note.keyCount;
		Controls.setKeys(keyCount);
		coverOn = [for (i in 0...keyCount * 2) false];

		var stageName:String = chart.stage != null ? chart.stage : "default";
		var stageData:Dynamic = Paths.json('data/stages/$stageName.json');
		if (stageData == null) // stage que o mod não trouxe
			stageData = Paths.json('data/stages/default.json');
		defaultZoom = stageData.zoom != null ? stageData.zoom : 0.9;
		FlxG.camera.zoom = defaultZoom;
		stageZoom = defaultZoom;
		var front:Array<FlxSprite> = [];
		var objs:Array<Dynamic> = stageData.objects;
		for (o in objs) {
			if (Options.lowQuality && o.lowQuality == false)
				continue;
			var g = Paths.image(o.image);
			if (g == null)
				continue;
			var s = new FlxSprite(o.x, o.y, g);
			var sc:Float = o.scroll != null ? o.scroll : 1;
			s.scrollFactor.set(sc, sc);
			if (o.scale != null) {
				s.scale.set(o.scale, o.scale);
				s.updateHitbox();
			}
			s.antialiasing = Options.antialiasing;
			if (o.front == true)
				front.push(s);
			else
				add(s);
		}
		var oppPt = StagePoint.get(stageData, chart.player2Pos, "dad");
		var bfPt = StagePoint.get(stageData, chart.player1Pos, "bf");
		dad = Character.create(oppPt[0], oppPt[1], chart.player2, false);
		bf = Character.create(bfPt[0], bfPt[1], chart.player1, true);
		chars = [dad, bf];
		var exArr:Array<Dynamic> = chart.chars != null ? chart.chars : [];
		var gfPt = StagePoint.get(stageData, "gf", "gf");
		var ax:Float = gfPt[0];
		var ay:Float = gfPt[1];
		gfPoint = [ax + 200, ay + 200];
		for (ec in exArr) {
			var ox:Float = ec.dx != null ? ec.dx : 0;
			var oy:Float = ec.dy != null ? ec.dy : 0;
			var pt = StagePoint.get(stageData, ec.pos, "gf");
			var c = Character.create(pt[0] + ox, pt[1] + oy, Std.string(ec.id), false);
			chars.push(c);
			add(c);
		}
		add(dad);
		add(bf);
		for (s in front)
			add(s);

		camFollow = new FlxObject(0, 0, 1, 1);
		add(camFollow);
		FlxG.camera.follow(camFollow, LOCKON, 0.04);
		moveCam(true);
		FlxG.camera.focusOn(camFollow.getPosition());
		var instSnd = Paths.audio(Song.audioPath(songId, "Inst"));
		if (instSnd == null)
			instSnd = Paths.music("freakyMenu");
		inst = FlxG.sound.load(instSnd);
		inst.onComplete = endSong;
		var voiceSnd = Paths.audio(Song.audioPath(songId, "Voices"));
		if (voiceSnd != null)
			voices = FlxG.sound.load(voiceSnd);
		if (Controls.showHitbox) {
			var laneW = FlxG.width / keyCount;
			var laneColors = [0x38C24B99, 0x3800FFFF, 0x3812FA05, 0x38F9393F];

			camTop = new FlxCamera();
			camTop.bgColor = FlxColor.TRANSPARENT;
			FlxG.cameras.add(camTop, false);
			for (i in 0...keyCount) {
				var h = new FlxSprite(laneW * i, 0).makeGraphic(Std.int(laneW), FlxG.height, laneColors[Note.dirOf(i)]);
				h.alpha = 0;
				h.scrollFactor.set(0, 0);
				h.cameras = [camTop];
				hitbox.push(h);
				add(h);
			}
		}
		for (i in 0...keyCount) {
			var v = Options.vsliceHud;
			var sy:Float = downscroll ? FlxG.height - (v ? 174 : 150) : (v ? 24 : 50);
			var sx:Float = v ? 48 : 50;
			var oppStrum = new Strum(sx + Note.WIDTH * i, sy, i);
			oppStrum.setSkin(oppSkin);
			var plrStrum = new Strum(sx + Note.WIDTH * i + FlxG.width / 2, sy, i);
			plrStrum.setSkin(playerSkin);
			var slide:Float = downscroll ? -10 : 10;
			for (strum in [oppStrum, plrStrum]) {
				strum.cameras = [camHUD];
				strum.y -= slide;
				strum.alpha = 0;
				FlxTween.tween(strum, {y: strum.y + slide, alpha: 1}, 1, {ease: FlxEase.circOut, startDelay: 0.5 + 0.2 * i});
				add(strum);
			}
			oppStrums.push(oppStrum);
			playerStrums.push(plrStrum);
		}
		sustains = new FlxTypedGroup<FlxSprite>();
		notes = new FlxTypedGroup<Note>();
		splashes = new FlxTypedGroup<NoteSplash>();
		sustains.cameras = [camHUD];
		notes.cameras = [camHUD];
		splashes.cameras = [camHUD];
		add(sustains);
		add(notes);
		add(splashes);
		if (Options.vsliceHud && !Options.lowQuality)
			makeCovers();
		loadNotes();
		loadEvents();

		var hbBG = healthBarBG = new FlxSprite(0, downscroll ? FlxG.height * 0.1 : FlxG.height * 0.9, Paths.image("game/healthBar"));
		hbBG.screenCenter(X);
		hbBG.cameras = [camHUD];
		add(hbBG);
		healthBar = new FlxBar(hbBG.x + 4, hbBG.y + 4, FlxBarFillDirection.RIGHT_TO_LEFT, Std.int(hbBG.width - 8), Std.int(hbBG.height - 8), this, "health", 0, 2);
		barColors();
		healthBar.cameras = [camHUD];
		add(healthBar);
		iconP1 = new HealthIcon(bf.icon, true);
		iconP2 = new HealthIcon(dad.icon, false);
		iconP1.cameras = [camHUD];
		iconP2.cameras = [camHUD];
		add(iconP2);
		add(iconP1);
		scoreTxt = new FlxText(hbBG.x + hbBG.width / 2 - 235, hbBG.y + 50, 0, "", 20);
		scoreTxt.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, FlxTextAlign.RIGHT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		scoreTxt.borderSize = 1.25;
		scoreTxt.cameras = [camHUD];
		add(scoreTxt);
		scoreTxt.visible = Options.get("showScore") == true;
		if (Options.vsliceHud) {
			scoreTxt.setPosition(hbBG.x + hbBG.width - 190, hbBG.y + 30);
			scoreTxt.alignment = FlxTextAlign.LEFT;
			scoreTxt.borderSize = 1;
		}
		updateScore();

		if (!useDefaultHud) {
			healthBar.visible = healthBarBG.visible = false;
			iconP1.visible = iconP2.visible = false;
			scoreTxt.visible = false;
		}

		callScript("onCreatePost");

		preload();
		popups = new FlxTypedGroup<FlxSprite>();
		popups.cameras = [camHUD];
		add(popups);

		if (cutsceneSeen != songId) {
			cutscene = Cutscene.load(songId, this);
			if (cutscene != null)
				camHUD.visible = false;
		}
	}

	/** Toca videos/<nome>.mp4 pausando o jogo. Toque ou Enter pula. */
	public function playVideo(name:String):Void {
		#if VIDEO_ALLOWED
		var src:Dynamic = Paths.video(name);
		if (src == null) {
			trace('Video nao encontrado: $name');
			return;
		}
		openSubState(new VideoSubState(src));
		#end
	}

	/** who: "bf"/"player", "dad"/"opponent" ou nada (os dois). */
	public function setNoteSkin(skin:String, ?who:String):Void {
		if (Paths.sparrow("game/notes/" + skin) == null)
			return;
		if (who == null || who == "bf" || who == "player") {
			playerSkin = skin;
			for (s in playerStrums)
				s.setSkin(skin);
		}
		if (who == null || who == "dad" || who == "opponent") {
			oppSkin = skin;
			for (s in oppStrums)
				s.setSkin(skin);
		}
		if (notes != null)
			for (n in notes.members)
				if (n != null && n.alive)
					n.setSkin(n.mustPress ? playerSkin : oppSkin);
	}

	public function cutsceneCamera(target:String):Void {
		var p = focusPoint(target == "dad" ? 0 : (target == "bf" ? 1 : -1));
		camFollow.setPosition(p[0], p[1]);
	}

	public function cutsceneAnim(target:String, name:String):Void {
		var c = target == "bf" ? bf : dad;
		c.playAnim(name);
	}

	// Carrega antes da musica o que antes travava no primeiro uso.
	function preload():Void {
		for (k in ["sick", "good", "bad", "shit", "ready", "set", "go"])
			Paths.image(k == "ready" || k == "set" || k == "go" ? 'game/$k' : 'game/score/$k');
		for (i in 0...10)
			Paths.image('game/score/num$i');
		for (k in ["intro3", "intro2", "intro1", "introGo", "missnote1", "missnote2", "missnote3"])
			Paths.sfx(k);
		if (Options.splashes && !Options.lowQuality)
			Paths.sparrow("game/splashes/" + NoteSplash.skin);
	}

	// Reaproveita sprites de popup em vez de criar e destruir a cada acerto.
	function barColors():Void {
		if (Options.vsliceHud)
			healthBar.createFilledBar(0xFFFF0000, 0xFF66FF33);
		else
			healthBar.createFilledBar(dad.healthColor, bf.healthColor);
	}

	// hold covers: 0-3 oponente, 4-7 jogador
	function makeCovers():Void {
		// um atlas so (o vermelho); o shader gira a cor pra cada pista
		var hues = [-38 / 360, -178 / 360, 119 / 360, 0.0];
		var sats = [1.0, 1.5, 1.45, 1.0];
		var tints = [0xFFE070C8, 0xFF40E0E0, 0xFF50E040, 0xFFFF7070];
		var lanes = [];
		for (d in 0...4) {
			var sh = Options.shaders ? Shaders.load("coverHue") : null;
			if (sh != null) {
				sh.setFloat("uHue", hues[d]);
				sh.setFloat("uSat", sats[d]);
			}
			lanes.push(sh);
		}
		for (i in 0...keyCount * 2) {
			var s = new FlxSprite(-1000, -1000);
			s.frames = Paths.sparrow("game/covers/holdCoverRed");
			if (lanes[Note.dirOf(i % keyCount)] != null)
				s.shader = lanes[Note.dirOf(i % keyCount)];
			else
				s.color = tints[Note.dirOf(i % keyCount)];
			s.animation.addByPrefix("start", "holdCoverStartRed", 24, false);
			s.animation.addByPrefix("hold", "holdCoverRed0", 24, true);
			s.animation.addByPrefix("end", "holdCoverEndRed", 24, false);
			s.antialiasing = Options.antialiasing;
			s.cameras = [camHUD];
			s.visible = false;
			covers.push(s);
			add(s);
		}
	}

	function updateCovers():Void {
		if (covers.length == 0)
			return;
		var on = [for (i in 0...keyCount * 2) false];
		for (n in notes.members)
			if (n != null && n.alive && n.wasHit && n.sustainLength > 0 && Conductor.songPosition < n.strumTime + n.sustainLength - 30)
				on[n.lane + (n.mustPress ? keyCount : 0)] = true;
		for (i in 0...covers.length) {
			var s = covers[i];
			var strum = i < keyCount ? oppStrums[i] : playerStrums[i - keyCount];
			s.setPosition(strum.x - 110, strum.y - 103);
			if (on[i] && !coverOn[i]) {
				s.visible = true;
				s.animation.play("start", true);
			} else if (!on[i] && coverOn[i]) {
				if (i >= keyCount)
					s.animation.play("end", true);
				else
					s.visible = false;
			}
			coverOn[i] = on[i];
			var an = s.animation.curAnim;
			if (an != null && an.finished) {
				if (an.name == "start")
					s.animation.play("hold", true);
				else if (an.name == "end")
					s.visible = false;
			}
		}
	}

	function popupSprite(key:String):FlxSprite {
		var p = popups.getFirstDead();
		if (p == null)
			p = new FlxSprite();
		else
			popups.remove(p, true);
		popups.add(p);
		p.reset(0, 0);
		p.loadGraphic(Paths.image(key));
		p.scale.set(1, 1);
		p.updateHitbox();
		p.acceleration.set();
		p.alpha = 1;
		p.antialiasing = Options.antialiasing;
		p.screenCenter();
		return p;
	}

	function loadScripts():Void {
		var stageName:String = chart.stage != null ? chart.stage : "default";
		var paths:Array<String> = ["scripts/global.hx"];
		paths = paths.concat(Paths.list("scripts/global", "hx"));
		paths.push("data/hud.hx");
		paths = paths.concat(['stages/$stageName.hx', 'songs/$songId/script.hx', 'songs/$songId/modchart.hx']);
		paths = paths.concat(Paths.list('songs/$songId/scripts', "hx"));
		for (p in paths)
			for (src in Paths.scriptSources(p))
				scripts.push(new Script(src.code, src.name, this));
		#if LUA_ALLOWED
		var luaPaths:Array<String> = ["scripts/global.lua"].concat(Paths.list("scripts/global", "lua"));
		luaPaths = luaPaths.concat(["data/hud.lua", 'stages/$stageName.lua', 'songs/$songId/script.lua', 'songs/$songId/modchart.lua']);
		luaPaths = luaPaths.concat(Paths.list('songs/$songId/scripts', "lua"));
		for (p in luaPaths)
			for (src in Paths.scriptSources(p))
				scripts.push(new LuaScript(src.code, src.name, this));
		#end
	}
	public function callScript(fn:String, ?args:Array<Dynamic>):Bool
		return Script.callAll(scripts, fn, args);

	function loadNotes():Void {
		var secs:Array<Dynamic> = chart.notes;
		for (sec in secs) {
			var must:Bool = sec.mustHitSection == true;
			var sn:Array<Dynamic> = sec.sectionNotes;
			for (n in sn) {
				var d:Int = Std.int(n[1]);
				if (d < 0)
					continue;
				var sus:Float = n[2] != null ? n[2] : 0;
				var na:Array<Dynamic> = n;
				var chv:Int = (na.length > 3 && na[3] != null) ? Std.int(na[3]) : -1;
				unspawn.push({t: n[0], d: d % keyCount, sus: sus > 0 ? sus : 0, p: d < keyCount ? must : !must, ch: chv, kind: na.length > 4 ? Std.string(na[4]) : ""});
			}
		}
		unspawn.sort(function(a, b) return Std.int(a.t - b.t));
	}

	public function singer(mustPress:Bool, ch:Int):Character
		return (ch >= 0 && ch < chars.length) ? chars[ch] : (mustPress ? bf : dad);

	function num(s:String, d:Float):Float {
		var v = Std.parseFloat(s);
		return Math.isNaN(v) ? d : v;
	}

	function loadEvents():Void {
		for (e in SongEvents.load(songId, chart, chart.bpm))
			(SongEvents.isCam(e.name) ? camList : evList).push(e);
	}

	function focusPoint(slot:Int):Array<Float> {
		if (slot < 0 || slot >= chars.length)
			return [gfPoint[0], gfPoint[1]];
		var m = chars[slot].getMidpoint();
		return [m.x + (slot == 1 ? -100 : 150), m.y - 100];
	}

	function fireCamera(ev:SongEv):Void {
		var p = ev.p;
		if (callScript("onEvent", [ev.name, Std.string(p[0]), Std.string(p[1]), p]))
			return;
		var n = SongEvents.num;
		var cam = FlxG.camera;
		switch (ev.name) {
			case "Camera Movement":
				FlxG.camera.follow(null);
				var pt = focusPoint(Std.int(n(p[0], 1)));
				camDir.goTo(cam, pt[0] + n(p[5], 0), pt[1] + n(p[6], 0), p[1] != false, n(p[2], 4), Std.string(p[3]), Std.string(p[4]), ev.t);
			case "Camera Position":
				FlxG.camera.follow(null);
				var rel = p[6] == true;
				camDir.goTo(cam, (rel ? camDir.x : 0) + n(p[0], 0), (rel ? camDir.y : 0) + n(p[1], 0), p[2] != false, n(p[3], 4), Std.string(p[4]), Std.string(p[5]), ev.t);
			case "Camera Zoom":
				var hud = p[2] == "camHUD";
				var from = hud ? hudZoom : defaultZoom;
				var to = n(p[1], from);
				if (p[6] == "stage" && !hud)
					to *= stageZoom;
				if (p[7] == true)
					to *= from;
				if (p[0] == false || n(p[3], 0) <= 0) {
					camDir.stopZoom();
					setZoom(to, hud);
				} else
					camDir.zoomTo(from, to, n(p[3], 4), Std.string(p[4]), Std.string(p[5]), ev.t, hud);
			case "Camera Flash":
				var col:FlxColor = Std.int(n(p[1], -1));
				var target = p[3] == "camGame" ? cam : camHUD;
				var secs = n(p[2], 4) * Conductor.stepCrochet / 1000;
				if (p[0] == true)
					target.fade(col, secs, false, function() target.stopFX(), true);
				else
					target.flash(col, secs, null, true);
			case "Camera Shake":
				cam.shake(n(p[0], 0.01), n(p[1], 0.3));
			case "Zoom Bump":
				cam.zoom += n(p[0], 0.03);
				camHUD.zoom += n(p[1], 0.05);
			case "Camera Focus":
				camSlot = Std.int(n(p[0], -1));
				releaseFreeCam();
				moveCam(sectionMustHit(Std.int(Math.max(0, curStep) / 16)));
			default:
		}
	}

	function setZoom(z:Float, hud:Bool):Void {
		if (hud) {
			hudZoom = z;
			camHUD.zoom = z;
		} else {
			defaultZoom = z;
			FlxG.camera.zoom = z;
		}
	}

	function swapChar(slot:Int, id:String):Void {
		if (slot < 0 || slot >= chars.length || id == null || id == "")
			return;
		var old = chars[slot];
		var nu = Character.create(old.x, old.y, id, old.isPlayer);
		var idx = members.indexOf(old);
		remove(old, true);
		insert(idx < 0 ? members.length : idx, nu);
		old.destroy();
		chars[slot] = nu;
		if (slot == 0)
			dad = nu;
		if (slot == 1)
			bf = nu;
		if (slot < 2) {
			var oi = slot == 1 ? iconP1 : iconP2;
			var ni = new HealthIcon(nu.icon, slot == 1);
			ni.cameras = [camHUD];
			var ii = members.indexOf(oi);
			remove(oi, true);
			insert(ii < 0 ? members.length : ii, ni);
			oi.destroy();
			if (slot == 1)
				iconP1 = ni;
			else
				iconP2 = ni;
			barColors();
			healthBar.updateBar();
		}
	}

	function fireEvent(name:String, v1:String, v2:String, t:Float):Void {
		if (callScript("onEvent", [name, v1, v2]))
			return;
		switch (name) {
			case "HUD Alpha":
				var a = num(v1, 1);
				var d = num(v2, 0);
				if (d <= 0)
					camHUD.alpha = a;
				else
					FlxTween.num(camHUD.alpha, a, d, null, function(v:Float) camHUD.alpha = v);
			case "Change BPM":
				var b = num(v1, 0);
				if (b > 0) {
					bpmStep += (t - bpmTime) / Conductor.stepCrochet;
					bpmTime = t;
					Conductor.setBpm(b);
				}
			case "Scroll Speed":
				var sp = Math.isNaN(fixedSpeed) ? num(v1, speed) : fixedSpeed;
				var d = num(v2, 0);
				if (d <= 0) {
					speed = sp;
					pxMs = 0.45 * sp;
				} else
					FlxTween.num(speed, sp, d, {ease: FlxEase.quadInOut}, function(v:Float) {
						speed = v;
						pxMs = 0.45 * v;
					});
			case "Change Character":
				swapChar(Std.int(num(v1, 1)), v2);
			case "Play Anim":
				var i = Std.int(num(v1, 1));
				if (i >= 0 && i < chars.length)
					chars[i].playAnim(v2);
			default:
		}
	}

	function startSong():Void {
		started = true;
		Conductor.songPosition = -offset;
		inst.play();
		if (voices != null)
			voices.play();
		lastTime = -1;
		callScript("onSongStart");
	}

	function endSong():Void {
		if (callScript("onSongEnd"))
			return;
		if (isStoryMode) {
			campaignScore += score;
			storyPlaylist.shift();
			if (storyPlaylist.length > 0) {
				// próxima música da semana
				songId = storyPlaylist[0];
				TransitionSubState.go(new PlayState());
			} else {
				if (!botplay && !practice)
					Highscore.save("week-" + storyWeek + "-" + difficulty, campaignScore);
				TransitionSubState.go(new StoryMenuState());
			}
			return;
		}
		if (!botplay && !practice)
			Highscore.save(Song.scoreId(songId, difficulty), score);
		TransitionSubState.go(new FreeplayState());
	}

	override function openSubState(s:flixel.FlxSubState):Void {
		#if VIDEO_ALLOWED
		if (!Std.isOfType(s, VideoSubState))
		#end
			callScript(dead ? "onGameOver" : "onPause");
		if (!dead) {
			persistentUpdate = false;
			FlxG.camera.follow(null);
		}
		if (started && !dead) {
			inst.pause();
			if (voices != null)
				voices.pause();
		}
		super.openSubState(s);
	}

	override function closeSubState():Void {
		super.closeSubState();
		if (!dead) {
			persistentUpdate = true;
			if (!camDir.active) {
				FlxG.camera.follow(camFollow, LOCKON, 0.04);
				FlxG.camera.focusOn(camFollow.getPosition());
			}
		}
		callScript("onResume");
		if (started && !dead) {
			inst.resume();
			if (voices != null)
				voices.resume();
			lastTime = -1;
		}
	}

	override function update(elapsed:Float):Void {
		Controls.update();
		super.update(elapsed);
		if (Controls.back || (Controls.tap && Controls.inPauseZone(Controls.tapX, Controls.tapY))) {
			openSubState(new PauseSubState(camHUD));
			return;
		}

		// zoeira (opcoes secretas)
		if (Options.get("rainbowHud") == true && scoreTxt != null)
			scoreTxt.color = FlxColor.fromHSB((Conductor.songPosition / 8) % 360, 1, 1);
		if (Options.get("drunkCam") == true)
			FlxG.camera.angle = Math.sin(Conductor.songPosition / 700) * 3;

		if (cutscene != null) {
			if (cutscene.update(elapsed, Controls.accept || Controls.tap)) {
				cutscene = null;
				cutsceneSeen = songId;
				camHUD.visible = true;
				moveCam(sectionMustHit(0));
			}
			return;
		}

		if (!started) {
			Conductor.songPosition += elapsed * 1000;
			if (Conductor.songPosition >= -offset)
				startSong();
		} else {
			if (inst.time != lastTime) {
				lastTime = inst.time;
				Conductor.songPosition = inst.time - offset;
			} else
				Conductor.songPosition += elapsed * 1000;
			if (voices != null && Math.abs(voices.time - inst.time) > 40)
				voices.time = inst.time;
		}

		while (evIdx < evList.length && evList[evIdx].t <= Conductor.songPosition) {
			var ev = evList[evIdx++];
			fireEvent(ev.name, Std.string(ev.p[0]), Std.string(ev.p[1]), ev.t);
		}
		// eventos de câmera no tempo 0 valem já na contagem
		while (camEvIdx < camList.length && camList[camEvIdx].t <= Math.max(Conductor.songPosition, 0))
			fireCamera(camList[camEvIdx++]);
		var step = Math.floor(bpmStep + (Conductor.songPosition - bpmTime) / Conductor.stepCrochet + 0.001);
		if (step != curStep) {
			curStep = step;
			stepHit(step);
			if (step % 4 == 0)
				beatHit(Std.int(step / 4));
		}
		while (unspawnIdx < unspawn.length && unspawn[unspawnIdx].t - Conductor.songPosition < 1800 / speed) {
			var d = unspawn[unspawnIdx++];
			var free = notePool[d.d + (d.sus > 0 ? keyCount : 0) + (d.p ? keyCount * 2 : 0)];
			var n = free.pop();
			if (n == null)
				n = new Note(d.t, d.d, d.sus, d.p);
			else
				n.reuse(d.t, d.sus, d.p);
			n.setSkin(d.p ? playerSkin : oppSkin);
			n.ch = d.ch;
			n.kind = d.kind;
			n.color = d.kind == "Hurt Note" ? 0xFF555555 : FlxColor.WHITE;
			notes.add(n);
			if (n.sustain != null)
				sustains.add(n.sustain);
			if (n.tail != null)
				sustains.add(n.tail);
			callScript("onNoteSpawn", [n]);
		}

		handleInput();
		updateNotes(elapsed);
		updateHud(elapsed);
		var zt = camDir.updateZoom(Conductor.songPosition);
		if (zt != null)
			setZoom(zt.z, zt.hud);
		camDir.updateScroll(FlxG.camera, Conductor.songPosition, elapsed);
		if (scripts.length > 0) {
			callScript("onUpdate", [elapsed]);
			callScript("onUpdatePost", [elapsed]);
		}

		if (health <= 0 && !dead && !practice && !botplay) {
			dead = true;
			inst.pause();
			if (voices != null)
				voices.pause();
			persistentUpdate = false;
			persistentDraw = false;
			var m = bf.getMidpoint();
			camFollow.setPosition(m.x - 100, m.y - 100);
			if (camDir.active)
				FlxG.camera.follow(camFollow, LOCKON, 0.04);
			openSubState(new GameOverSubState(bf.x, bf.y, camFollow));
		}
	}

	/** Devolve a câmera pro mustHitSection/camFollow (e pros scripts). Scripts podem chamar game.releaseFreeCam(). */
	public function releaseFreeCam():Void {
		if (!camDir.active)
			return;
		camDir.release();
		FlxG.camera.follow(camFollow, LOCKON, 0.04);
	}

	// a câmera livre dura até a próxima troca de seção, a não ser que chegue outro evento de câmera nela
	function freeCamExpired():Bool {
		if (!camDir.active)
			return false;
		var half = Conductor.stepCrochet * 0.5;
		if (Conductor.songPosition - camDir.lastT <= half)
			return false;
		if (camEvIdx < camList.length) {
			var nx = camList[camEvIdx];
			if ((nx.name == "Camera Movement" || nx.name == "Camera Position") && nx.t <= Conductor.songPosition + Conductor.stepCrochet)
				return false;
		}
		return true;
	}

	function stepHit(s:Int):Void {
		if (s >= 0 && s % 16 == 0) {
			if (freeCamExpired())
				releaseFreeCam();
			moveCam(sectionMustHit(Std.int(s / 16)));
		}
		callScript("onStepHit", [s]);
	}
	function beatHit(b:Int):Void {
		if (b < 0)
			countdown(b + 4);
		if (b % 2 == 0) {
			for (c in chars)
				c.danceIfIdle();
		}
		if (b >= 0 && b % 4 == 0 && Options.camZooming) {
			FlxG.camera.zoom += 0.015;
			camHUD.zoom += 0.03;
		}
		iconP1.scale.set(1.2, 1.2);
		iconP2.scale.set(1.2, 1.2);
		callScript("onBeatHit", [b]);
	}
	function countdown(i:Int):Void {
		if (callScript("onCountdown", [i]))
			return;
		var snd = ["intro3", "intro2", "intro1", "introGo"];
		var img = [null, "ready", "set", "go"];
		var s = Paths.sfx(snd[i]);
		if (s != null)
			FlxG.sound.play(s, 0.6);
		if (img[i] != null) {
			var spr = new FlxSprite(0, 0, Paths.image("game/" + img[i]));
			spr.screenCenter();
			spr.cameras = [camHUD];
			add(spr);
			FlxTween.tween(spr, {alpha: 0, y: spr.y + 100}, Conductor.crochet / 1000, {ease: FlxEase.cubeInOut, onComplete: function(_) {
				remove(spr);
				spr.destroy();
			}});
		}
	}
	function sectionMustHit(i:Int):Bool {
		var secs:Array<Dynamic> = chart.notes;
		return i < secs.length ? secs[i].mustHitSection == true : true;
	}
	function moveCam(mustHit:Bool):Void {
		if (callScript("onCameraMove", [mustHit]))
			return;
		var c:Character = (camSlot >= 0 && camSlot < chars.length) ? chars[camSlot] : (mustHit ? bf : dad);
		var m = c.getMidpoint();
		camFollow.setPosition(m.x + (c == bf ? -100 : (c == dad ? 150 : 0)), m.y - 100);
	}
	function handleInput():Void {
		for (i in 0...keyCount) {
			var strum = playerStrums[i];
			if (botplay)
				continue;
			if (Controls.justPressed[i]) {
				var target:Note = null;
				for (n in notes.members) {
					if (n == null || !n.alive || !n.mustPress || n.wasHit || n.tooLate || n.lane != i)
						continue;
					if (Math.abs(n.strumTime - Conductor.songPosition) > hitWindow)
						continue;
					if (target == null || n.strumTime < target.strumTime)
						target = n;
				}
				if (target != null)
					goodHit(target);
				else if (Options.ghostTapping)
					strum.play("press");
				else {
					strum.play("press");
					callScript("onGhostTap", [i]);
					ghostMiss(i);
				}
			}
			if (Controls.released[i])
				strum.play("static");
		}
	}
	function ghostMiss(lane:Int):Void {
		health -= ghostDamage;
		combo = 0;
		misses++;
		score -= 10;
		bf.sing(lane, true);
		if (voices != null)
			voices.volume = 0;
		FlxG.sound.play(Paths.sfx("missnote" + FlxG.random.int(1, 3)), 0.2);
		updateScore();
	}
	function goodHit(n:Note):Void {
		var diff = Math.abs(n.strumTime - Conductor.songPosition);
		var r = diff <= sickWindow ? "sick" : (diff <= goodWindow ? "good" : (diff <= badWindow ? "bad" : "shit"));
		if (callScript("onNoteHitPre", [n, r]))
			return;
		if (n.kind == "Hurt Note") {
			n.wasHit = true;
			n.visible = false;
			n.sustainLength = 0;
			health -= hurtDamage;
			combo = 0;
			misses++;
			bf.sing(n.lane, true);
			updateScore();
			return;
		}
		var pts = switch (r) {
			case "sick": sickScore;
			case "good": goodScore;
			case "bad": badScore;
			default: shitScore;
		}
		hits += switch (r) {
			case "sick": 1.0;
			case "good": 0.75;
			case "bad": 0.5;
			default: 0.25;
		}
		health += switch (r) {
			case "sick": sickHealth;
			case "good": goodHealth;
			case "bad": badHealth;
			default: shitHealth;
		}
		total++;
		score += pts;
		combo++;
		if (combo == 69 && Options.get("nice69") == true)
			showNice();
		n.wasHit = true;
		n.visible = false;
		playerStrums[n.lane].play("confirm");
		playSing(singer(true, n.ch), n);
		if (voices != null)
			voices.volume = 1;
		popup(r);
		if (r == "sick")
			spawnSplash(n, playerStrums[n.lane]);
		updateScore();
		callScript("onNoteHit", [n, r]);
	}

	function playSing(c:Character, n:Note):Void {
		if (n.kind == "No Animation")
			return;
		if (n.kind == "Alt Animation" && c.animation.exists(Character.SING_ANIMS[Note.dirOf(n.lane)] + "-alt")) {
			c.playAnim(Character.SING_ANIMS[Note.dirOf(n.lane)] + "-alt");
			c.holdTimer = 0;
		} else
			c.sing(n.lane);
	}

	function showNice():Void {
		var t = new FlxText(0, FlxG.height * 0.35, FlxG.width, "nice.", 64);
		t.setFormat(Paths.font("vcr.ttf"), 64, FlxColor.WHITE, FlxTextAlign.CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		t.cameras = [camHUD];
		add(t);
		FlxTween.tween(t, {alpha: 0, y: t.y - 60}, 1.2, {startDelay: 0.4, onComplete: function(_) {
			remove(t, true);
			t.destroy();
		}});
	}

	function missNote(n:Note):Void {
		n.tooLate = true;
		if (n.kind == "Hurt Note")
			return;
		if (callScript("onMissPre", [n]))
			return;
		health -= missDamage;
		combo = 0;
		misses++;
		total++;
		score -= 10;
		singer(true, n.ch).sing(n.lane, true);
		if (voices != null)
			voices.volume = 0;
		FlxG.sound.play(Paths.sfx("missnote" + FlxG.random.int(1, 3)), 0.2);
		updateScore();
		callScript("onMiss", [n]);
	}

	public function spawnSplash(n:Note, strum:Strum):Void {
		if (!Options.splashes || Options.lowQuality)
			return;
		var sp:NoteSplash = splashes.recycle(NoteSplash);
		sp.revive();
		sp.setup(strum, n.lane);
		if (callScript("onSplash", [sp, n]))
			sp.kill();
	}

	function opponentHit(n:Note):Void {
		n.wasHit = true;
		playSing(singer(false, n.ch), n);
		oppStrums[n.lane].play("confirm");
		oppStrums[n.lane].resetTimer = 0.15;
		if (voices != null)
			voices.volume = 1;
		callScript("onOpponentHit", [n]);
	}

	function updateNotes(elapsed:Float):Void {
		var kill = killList;
		kill.resize(0);
		for (n in notes.members) {
			if (n == null || !n.alive)
				continue;
			var strum = (n.mustPress ? playerStrums : oppStrums)[n.lane];
			var end = n.strumTime + n.sustainLength;
			n.x = strum.x + (strum.width - n.width) / 2;
			if (!n.wasHit)
				n.y = strum.y + (n.strumTime - Conductor.songPosition) * pxMs * (downscroll ? -1 : 1);
			n.visible = !n.wasHit;
			n.alpha = n.tooLate ? 0.35 : 1;

			if (!n.mustPress && !n.wasHit && n.strumTime <= Conductor.songPosition)
				opponentHit(n);
			if (botplay && n.mustPress && !n.wasHit && !n.tooLate && n.kind != "Hurt Note" && n.strumTime <= Conductor.songPosition) {
				goodHit(n);
				playerStrums[n.lane].resetTimer = 0.15;
			}
			if (n.mustPress && !n.wasHit && !n.tooLate && Conductor.songPosition - n.strumTime > hitWindow)
				missNote(n);

			if (n.sustain != null)
				layoutSustain(n, strum, end);

			if (n.wasHit) {
				if (n.mustPress && n.sustainLength > 0 && Conductor.songPosition < end) {
					if (botplay || Controls.pressed[n.lane]) {
						if (botplay)
							playerStrums[n.lane].resetTimer = 0.1;
						n.held = true;
						var hc = singer(true, n.ch);
						hc.holdTimer = 0;
						if (hc.animation.curAnim == null || hc.animation.curAnim.name != Character.SING_ANIMS[Note.dirOf(n.lane)])
							hc.sing(n.lane);
						health = Math.min(2, health + holdHeal * elapsed);
					} else if (Conductor.songPosition < end - 100) {
						kill.push(n);
						continue;
					}
				} else if (!n.mustPress && n.sustainLength > 0 && Conductor.songPosition < end) {
					singer(false, n.ch).holdTimer = 0;
					oppStrums[n.lane].resetTimer = 0.1;
				}
				if (Conductor.songPosition >= end)
					kill.push(n);
			} else if (n.tooLate && Conductor.songPosition - end > (downscroll ? FlxG.height - strum.y + 200 : strum.y + 200) / pxMs)
				kill.push(n);
		}
		for (n in kill) {
			notes.remove(n, true);
			if (n.sustain != null)
				sustains.remove(n.sustain, true);
			if (n.tail != null)
				sustains.remove(n.tail, true);
			notePool[n.lane + (n.sustain != null ? keyCount : 0) + (n.mustPress ? keyCount * 2 : 0)].push(n);
		}
	}
	function layoutSustain(n:Note, strum:Strum, end:Float):Void {
		var s = n.sustain;
		var t = n.tail;
		var center:Float;
		var len:Float;
		if (n.wasHit) {
			center = strum.y + strum.height / 2;
			len = (end - Conductor.songPosition) * pxMs;
		} else {
			center = n.y + n.height / 2;
			len = n.sustainLength * pxMs;
		}
		var a:Float = n.tooLate ? 0.25 : (Options.vsliceHud ? 1 : 0.6);
		if (len <= 2) {
			s.visible = false;
			if (t != null)
				t.visible = false;
			return;
		}
		var tailBase:Float = t == null ? 0 : t.frameHeight * Note.SCALE;
		var tailLen:Float = Math.min(tailBase, len);
		var pieceLen:Float = len - tailLen;
		s.visible = pieceLen > 0.5;
		if (s.visible) {
			s.alpha = a;
			s.scale.y = (pieceLen + 1) / s.frameHeight;
			s.updateHitbox();
			s.x = n.x + (n.width - s.width) / 2;
			s.y = downscroll ? center - pieceLen - 1 : center;
		}
		if (t != null) {
			t.visible = true;
			t.alpha = a;
			t.flipY = downscroll;
			t.scale.set(Note.SCALE, Note.SCALE * tailLen / tailBase);
			t.updateHitbox();
			t.x = n.x + (n.width - t.width) / 2;
			t.y = downscroll ? center - pieceLen - tailLen : center + pieceLen;
		}
	}
	function popup(r:String):Void {
		if (callScript("onPopup", [r]))
			return;
		var coolX = FlxG.width * 0.55 - 125;
		var parts:Array<FlxSprite> = [];
		var rating = popupSprite('game/score/$r');
		rating.x = coolX - 40;
		rating.y -= 60;
		rating.acceleration.y = 550;
		rating.velocity.y -= FlxG.random.int(140, 175);
		rating.velocity.x -= FlxG.random.int(0, 10);
		rating.setGraphicSize(Std.int(rating.width * 0.7));
		rating.updateHitbox();
		parts.push(rating);
		if (combo >= 10) {
			var cs = Std.string(combo);
			while (cs.length < 3)
				cs = "0" + cs;
			for (i in 0...cs.length) {
				var num = popupSprite('game/score/num' + cs.charAt(i));
				num.x = coolX + 43 * i - 90;
				num.y += 80;
				num.setGraphicSize(Std.int(num.width * 0.5));
				num.updateHitbox();
				num.acceleration.y = FlxG.random.int(200, 300);
				num.velocity.y -= FlxG.random.int(140, 160);
				num.velocity.x = FlxG.random.float(-5, 5);
				parts.push(num);
			}
		}
		if (Options.vsliceHud) {
			rating.x = FlxG.width * 0.474 - rating.width / 2;
			rating.y = FlxG.height * 0.45 - 60 - rating.height / 2;
			rating.velocity.x = 0;
			for (i in 1...parts.length) {
				parts[i].x = FlxG.width * 0.507 - 36 * (parts.length - i) - 65;
				parts[i].y = FlxG.height * 0.44;
			}
		}
		for (p in parts) {
			FlxTween.tween(p, {alpha: 0}, 0.2, {
				startDelay: Conductor.crochet * 0.002,
				onComplete: function(_) p.kill()
			});
		}
	}

	function updateScore():Void {
		var acc = total > 0 ? hits / total * 100 : 0;
		accuracy = acc;
		if (callScript("onUpdateScore", [score, misses, acc]))
			return;
		if (Options.vsliceHud) {
			scoreTxt.text = "Score: " + FlxStringUtil.formatMoney(score, false, true);
			return;
		}
		scoreTxt.text = Lang.get("game.score") + ':$score | ' + Lang.get("game.breaks") + ':$misses | ' + Lang.get("game.accuracy") + ':' + FlxMath.roundDecimal(acc, 2) + '%';
	}
	function updateHud(elapsed:Float):Void {
		health = FlxMath.bound(health, 0, 2);
		updateCovers();
		for (i in 0...hitbox.length)
			hitbox[i].alpha = Controls.pressed[i] ? 1 : Math.max(0, hitbox[i].alpha - elapsed * 9);

		if (!callScript("onUpdateIcons", [elapsed])) {
			var cx = healthBar.x + healthBar.width * (1 - health / 2);
			var iy = healthBar.y - 75;
			iconP1.setPosition(cx - 26, iy);
			iconP2.setPosition(cx - iconP2.frameWidth + 26, iy);
		}
		iconP1.animation.play(health < 0.4 ? "l" : "n");
		iconP2.animation.play(health > 1.6 ? "l" : "n");
		var k = Math.exp(-elapsed * 9);
		iconP1.scale.set(FlxMath.lerp(1, iconP1.scale.x, k), FlxMath.lerp(1, iconP1.scale.x, k));
		iconP2.scale.set(FlxMath.lerp(1, iconP2.scale.x, k), FlxMath.lerp(1, iconP2.scale.x, k));

		var z = Math.exp(-elapsed * 3.125);
		FlxG.camera.zoom = FlxMath.lerp(defaultZoom, FlxG.camera.zoom, z);
		camHUD.zoom = FlxMath.lerp(hudZoom, camHUD.zoom, z);
	}

	override function destroy():Void {
		callScript("onDestroy");
		#if LUA_ALLOWED
		for (s in scripts)
			if (Std.isOfType(s, LuaScript))
				(cast s : LuaScript).close();
		#end
		instance = null;
		Note.setKeys(4);
		Controls.setKeys(4);
		for (free in notePool)
			for (n in free) {
				if (n.sustain != null)
					n.sustain.destroy();
				if (n.tail != null)
					n.tail.destroy();
				n.destroy();
			}
		super.destroy();
	}
}

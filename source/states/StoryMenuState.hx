package states;

import backend.Controls;
import backend.Highscore;
import backend.Lang;
import backend.Paths;
import backend.Song;
import objects.MenuCharacter;
import objects.StoryMenuItem;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.graphics.FlxGraphic;
import flixel.group.FlxGroup;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.math.FlxMath;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;

typedef WeekDef = {
	var id:String;
	var name:String;
	var storyName:String;
	var songs:Array<String>;
	var chars:Array<String>;
	var diffs:Array<String>;
	var locked:Bool;
	var order:Float;
}

/**
 * Story Mode igual ao do FNF original (0.2.8): barra preta em cima, faixa amarela com
 * os 3 personagens, lista de semanas embaixo, TRACKS à esquerda e seletor de dificuldade.
 * As semanas ficam em data/weeks/<id>.json:
 * {name, storyName, order, songs:[...], weekCharacters:[dad, bf, gf], locked, difficulties?}
 */
class StoryMenuState extends FlxState {
	static var curWeek:Int = 0;

	var weeks:Array<WeekDef> = [];
	var curDifficulty:Int = 0;

	var scoreText:FlxText;
	var txtWeekTitle:FlxText;
	var txtTracklist:FlxText;
	var tracksSprite:FlxSprite;

	var grpWeekText:FlxTypedGroup<StoryMenuItem>;
	var grpWeekCharacters:FlxTypedGroup<MenuCharacter>;
	var grpLocks:FlxTypedGroup<FlxSprite>;

	var difficultySelectors:FlxGroup;
	var sprDifficulty:FlxSprite;
	var diffFallback:FlxText;
	var leftArrow:FlxSprite;
	var rightArrow:FlxSprite;
	var leftPress:Float = 0;
	var rightPress:Float = 0;

	var lerpScore:Float = 0;
	var intendedScore:Int = 0;

	var movedBack:Bool = false;
	var selectedWeek:Bool = false;
	var diffGraphics:Map<String, FlxGraphic> = new Map();

	public static function loadWeeks():Array<WeekDef> {
		var out:Array<WeekDef> = [];
		for (path in Paths.list("data/weeks", "json")) {
			var d:Dynamic = Paths.json(path);
			if (d == null || d.songs == null)
				continue;
			var id = path.substring(path.lastIndexOf("/") + 1, path.length - 5);
			var songs:Array<String> = [for (s in (d.songs : Array<Dynamic>)) Std.string(s)];
			if (songs.length == 0)
				continue;
			var chars:Array<String> = ["", "bf", "gf"];
			if (d.weekCharacters != null) {
				var wc:Array<Dynamic> = d.weekCharacters;
				chars = [for (i in 0...3) i < wc.length && wc[i] != null ? Std.string(wc[i]) : ""];
			}
			var diffs:Array<String> = d.difficulties != null ? [for (x in (d.difficulties : Array<Dynamic>)) Std.string(x)] : Song.difficulties(songs[0]);
			out.push({
				id: id,
				name: d.name != null ? Std.string(d.name) : id,
				storyName: d.storyName != null ? Std.string(d.storyName) : "",
				songs: songs,
				chars: chars,
				diffs: diffs,
				locked: d.locked == true,
				order: d.order != null ? d.order : 0
			});
		}
		out.sort(function(a, b) return a.order != b.order ? (a.order < b.order ? -1 : 1) : (a.id < b.id ? -1 : 1));
		return out;
	}

	override function create():Void {
		super.create();
		if (FlxG.sound.music == null || !FlxG.sound.music.playing)
			FlxG.sound.playMusic(Paths.music("freakyMenu"), 0.7);

		weeks = loadWeeks();
		if (weeks.length == 0) {
			var t = new FlxText(0, 0, FlxG.width, "NO WEEKS (data/weeks/*.json)", 32);
			t.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER);
			t.screenCenter();
			add(t);
			movedBack = false;
			return;
		}
		if (curWeek >= weeks.length)
			curWeek = 0;

		var ui = Paths.sparrow("storymenu/campaign_menu_UI_assets");

		scoreText = new FlxText(10, 10, 0, "", 36);
		scoreText.setFormat(Paths.font("vcr.ttf"), 32);

		txtWeekTitle = new FlxText(FlxG.width * 0.7, 10, 0, "", 32);
		txtWeekTitle.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, RIGHT);
		txtWeekTitle.alpha = 0.7;

		var yellowBG:FlxSprite = new FlxSprite(0, 56).makeGraphic(FlxG.width, 400, 0xFFF9CF51);

		grpWeekText = new FlxTypedGroup<StoryMenuItem>();
		add(grpWeekText);

		var blackBarThingie:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, 56, FlxColor.BLACK);
		add(blackBarThingie);

		grpWeekCharacters = new FlxTypedGroup<MenuCharacter>();

		grpLocks = new FlxTypedGroup<FlxSprite>();
		add(grpLocks);

		for (i in 0...weeks.length) {
			var weekThing = new StoryMenuItem(0, yellowBG.y + yellowBG.height + 10, weeks[i].id, weeks[i].name);
			weekThing.y += ((weekThing.height + 20) * i);
			weekThing.targetY = i - curWeek;
			weekThing.alpha = i == curWeek && !weeks[i].locked ? 1 : 0.6;
			grpWeekText.add(weekThing);
			weekThing.screenCenter(X);
			weekThing.antialiasing = true;

			if (weeks[i].locked) {
				var lock:FlxSprite = new FlxSprite(weekThing.width + 10 + weekThing.x);
				lock.frames = ui;
				lock.animation.addByPrefix("lock", "lock");
				lock.animation.play("lock");
				lock.ID = i;
				lock.antialiasing = true;
				grpLocks.add(lock);
			}
		}

		for (char in 0...3) {
			var c = new MenuCharacter((FlxG.width * 0.25) * (1 + char) - 150, 70);
			c.setCharacter(weeks[curWeek].chars[char]);
			grpWeekCharacters.add(c);
		}

		difficultySelectors = new FlxGroup();
		add(difficultySelectors);

		var ref = grpWeekText.members[0];
		leftArrow = new FlxSprite(0, ref.y + 10);
		leftArrow.frames = ui;
		leftArrow.animation.addByPrefix("idle", "arrow left");
		leftArrow.animation.addByPrefix("press", "arrow push left");
		leftArrow.animation.play("idle");
		leftArrow.antialiasing = true;
		// as setas ficam sempre dentro da tela, mesmo com a imagem da semana larga
		leftArrow.x = Math.min(ref.x + ref.width + 10, FlxG.width - 376 - 60 - 20);
		difficultySelectors.add(leftArrow);

		sprDifficulty = new FlxSprite(leftArrow.x, leftArrow.y);
		sprDifficulty.antialiasing = true;
		diffFallback = new FlxText(leftArrow.x + 60, leftArrow.y, 308, "", 40);
		diffFallback.setFormat(Paths.font("vcr.ttf"), 40, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
		difficultySelectors.add(sprDifficulty);
		difficultySelectors.add(diffFallback);

		rightArrow = new FlxSprite(leftArrow.x + 376, leftArrow.y);
		rightArrow.frames = ui;
		rightArrow.animation.addByPrefix("idle", "arrow right");
		rightArrow.animation.addByPrefix("press", "arrow push right", 24, false);
		rightArrow.animation.play("idle");
		rightArrow.antialiasing = true;
		difficultySelectors.add(rightArrow);

		add(yellowBG);
		add(grpWeekCharacters);

		tracksSprite = new FlxSprite(FlxG.width * 0.07, yellowBG.y + 435);
		var tg = Paths.image("storymenu/Menu_Tracks");
		if (tg != null)
			tracksSprite.loadGraphic(tg);
		tracksSprite.antialiasing = true;
		add(tracksSprite);

		txtTracklist = new FlxText(FlxG.width * 0.05, tracksSprite.y + 60, 0, "", 32);
		txtTracklist.setFormat(Paths.font("vcr.ttf"), 32, 0xFFE55777, CENTER);
		add(txtTracklist);

		add(scoreText);
		add(txtWeekTitle);

		curDifficulty = startDifficulty();
		changeDifficulty(0, false);
		updateText();
	}

	function startDifficulty():Int {
		var diffs = weeks[curWeek].diffs;
		var i = diffs.indexOf(PlayState.difficulty);
		if (i < 0)
			i = Std.int(Math.max(0, diffs.indexOf("normal")));
		return i;
	}

	override function update(elapsed:Float):Void {
		Controls.update();
		super.update(elapsed);
		if (weeks.length == 0) {
			if (Controls.tap || Controls.accept || Controls.back || Controls.swipeRight)
				TransitionSubState.go(new MainMenuState());
			return;
		}

		lerpScore = FlxMath.lerp(intendedScore, lerpScore, Math.exp(-elapsed * 24));
		if (Math.abs(lerpScore - intendedScore) <= 10)
			lerpScore = intendedScore;
		scoreText.text = Lang.get("story.score") + Math.round(lerpScore);

		txtWeekTitle.text = weeks[curWeek].storyName.toUpperCase();
		txtWeekTitle.x = FlxG.width - (txtWeekTitle.width + 10);

		difficultySelectors.visible = !weeks[curWeek].locked;
		grpLocks.forEach(function(lock:FlxSprite) {
			lock.y = grpWeekText.members[lock.ID].y;
		});

		if (leftPress > 0)
			leftPress -= elapsed;
		if (rightPress > 0)
			rightPress -= elapsed;

		if (movedBack || selectedWeek)
			return;

		var keys = FlxG.keys;
		var kLeft = keys.justPressed.LEFT;
		var kRight = keys.justPressed.RIGHT;
		#if FLX_GAMEPAD
		var gp = FlxG.gamepads.lastActive;
		if (gp != null) {
			kLeft = kLeft || gp.justPressed.DPAD_LEFT;
			kRight = kRight || gp.justPressed.DPAD_RIGHT;
		}
		#end
		var holdLeft = keys.pressed.LEFT #if FLX_GAMEPAD || (gp != null && gp.pressed.DPAD_LEFT) #end;
		var holdRight = keys.pressed.RIGHT #if FLX_GAMEPAD || (gp != null && gp.pressed.DPAD_RIGHT) #end;
		leftArrow.animation.play(holdLeft || leftPress > 0 ? "press" : "idle");
		rightArrow.animation.play(holdRight || rightPress > 0 ? "press" : "idle");

		if (Controls.back) {
			goBack();
			return;
		}
		if (Controls.next)
			changeWeek(1);
		if (Controls.prev)
			changeWeek(-1);

		// teclado/controle: esquerda/direita trocam a dificuldade (como no original).
		// toque: arrastar pra esquerda troca a dificuldade, arrastar pra direita volta.
		if (kLeft)
			changeDifficulty(-1);
		else if (kRight)
			changeDifficulty(1);
		else if (Controls.swipeLeft)
			changeDifficulty(1);
		else if (Controls.swipeRight) {
			goBack();
			return;
		}

		if (Controls.accept) {
			selectWeek();
			return;
		}
		if (Controls.tap)
			handleTap(Controls.tapX, Controls.tapY);
	}

	function handleTap(x:Float, y:Float):Void {
		if (difficultySelectors.visible) {
			if (hit(leftArrow, x, y, 20)) {
				leftPress = 0.12;
				changeDifficulty(-1);
				return;
			}
			if (hit(rightArrow, x, y, 20)) {
				rightPress = 0.12;
				changeDifficulty(1);
				return;
			}
		}
		for (i in 0...grpWeekText.members.length) {
			var it = grpWeekText.members[i];
			if (y > 456 && x > it.x && x < it.x + it.width && Math.abs(y - (it.y + it.height / 2)) < it.height / 2 + 10) {
				if (i == curWeek)
					selectWeek();
				else
					changeWeek(i - curWeek);
				return;
			}
		}
	}

	function hit(s:FlxSprite, x:Float, y:Float, pad:Float):Bool
		return x > s.x - pad && x < s.x + s.width + pad && y > s.y - pad && y < s.y + s.height + pad;

	function goBack():Void {
		FlxG.sound.play(Paths.sfx("menu/cancel"), 0.6);
		movedBack = true;
		TransitionSubState.go(new MainMenuState());
	}

	function selectWeek():Void {
		var w = weeks[curWeek];
		if (w.locked) {
			FlxG.sound.play(Paths.sfx("menu/cancel"), 0.6);
			return;
		}
		FlxG.sound.play(Paths.sfx("menu/confirm"), 0.7);
		grpWeekText.members[curWeek].startFlashing();
		for (c in grpWeekCharacters.members)
			c.confirm();
		selectedWeek = true;

		PlayState.isStoryMode = true;
		PlayState.storyPlaylist = w.songs.copy();
		PlayState.storyWeek = w.id;
		PlayState.campaignScore = 0;
		PlayState.songId = w.songs[0];
		PlayState.difficulty = w.diffs[curDifficulty];
		if (FlxG.sound.music != null)
			FlxG.sound.music.fadeOut(0.8);
		new FlxTimer().start(1, function(_) TransitionSubState.go(new PlayState()));
	}

	function diffGraphic(diff:String):FlxGraphic {
		if (diffGraphics.exists(diff))
			return diffGraphics.get(diff);
		var g = Paths.exists('images/storymenu/menudifficulties/$diff.png') ? Paths.image('storymenu/menudifficulties/$diff') : null;
		diffGraphics.set(diff, g);
		return g;
	}

	function changeDifficulty(change:Int = 0, animate:Bool = true):Void {
		var diffs = weeks[curWeek].diffs;
		curDifficulty = (curDifficulty + change + diffs.length) % diffs.length;
		var diff = diffs[curDifficulty];

		var g = diffGraphic(diff);
		if (g != null) {
			sprDifficulty.visible = true;
			diffFallback.visible = false;
			sprDifficulty.loadGraphic(g);
			sprDifficulty.updateHitbox();
			sprDifficulty.x = leftArrow.x + 60 + (308 - sprDifficulty.width) / 2;
		} else {
			sprDifficulty.visible = false;
			diffFallback.visible = true;
			diffFallback.text = diff.toUpperCase();
		}
		var target:FlxSprite = g != null ? sprDifficulty : diffFallback;
		target.alpha = 0;
		target.y = leftArrow.y - 15;
		intendedScore = Highscore.get("week-" + weeks[curWeek].id + "-" + diff);
		if (!animate) {
			target.y = leftArrow.y + 15;
			target.alpha = 1;
			return;
		}
		FlxTween.tween(target, {y: leftArrow.y + 15, alpha: 1}, 0.07);
	}

	function changeWeek(change:Int = 0):Void {
		var prevDiff:String = weeks[curWeek].diffs[curDifficulty];
		curWeek += change;
		if (curWeek >= weeks.length)
			curWeek = 0;
		if (curWeek < 0)
			curWeek = weeks.length - 1;

		var n:Int = 0;
		for (item in grpWeekText.members) {
			item.targetY = n - curWeek;
			item.alpha = (item.targetY == 0 && !weeks[curWeek].locked) ? 1 : 0.6;
			n++;
		}
		FlxG.sound.play(Paths.sfx("menu/scroll"), 0.4);

		// mantém a dificuldade escolhida se a nova semana tiver ela
		var keep = weeks[curWeek].diffs.indexOf(prevDiff);
		curDifficulty = keep < 0 ? startDifficulty() : keep;
		changeDifficulty(0, false);
		updateText();
	}

	function updateText():Void {
		var w = weeks[curWeek];
		for (i in 0...3)
			grpWeekCharacters.members[i].setCharacter(w.chars[i]);

		var names:Array<String> = [];
		for (id in w.songs) {
			var m:Dynamic = Song.meta(id);
			names.push(m != null && m.name != null ? Std.string(m.name) : id);
		}
		txtTracklist.text = names.join("\n").toUpperCase();
		txtTracklist.screenCenter(X);
		txtTracklist.x -= FlxG.width * 0.35;
		intendedScore = Highscore.get("week-" + w.id + "-" + w.diffs[curDifficulty]);
	}
}

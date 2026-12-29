package states;

import backend.Controls;
import backend.Highscore;
import backend.Lang;
import backend.Options;
import backend.Paths;
import backend.Song;
import objects.Alphabet;
import objects.HealthIcon;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.math.FlxMath;
import flixel.tweens.FlxTween;
import flixel.text.FlxText;
import flixel.util.FlxColor;
class FreeplayState extends FlxState {
	static var curSelected:Int = 0;

	var songs:Array<Dynamic>;
	var bg:FlxSprite;
	var useColors:Bool = false;
	var colorTween:FlxTween;
	var grpSongs:FlxTypedGroup<Alphabet>;
	var icons:Array<HealthIcon> = [];
	var scoreText:FlxText;
	var diffText:FlxText;
	var scoreBG:FlxSprite;
	var lerpScore:Float = 0;
	var intendedScore:Int = 0;
	var leaving:Bool = false;

	override function create():Void {
		super.create();
		if (FlxG.sound.music == null || !FlxG.sound.music.playing)
			FlxG.sound.playMusic(Paths.music("freakyMenu"), 0.7);

		songs = Song.list();
		for (s in songs)
			if (s.color != null)
				useColors = true;
		bg = new FlxSprite(0, 0, Paths.image(useColors ? "menus/menuDesat" : "menus/menuBGBlue"));
		bg.antialiasing = Options.antialiasing;
		add(bg);

		grpSongs = new FlxTypedGroup<Alphabet>();
		add(grpSongs);
		for (i in 0...songs.length) {
			var t = new Alphabet(0, 70 * i + 30, songs[i].name);
			t.isMenuItem = true;
			t.targetY = i;
			grpSongs.add(t);
			var icon = new HealthIcon(songs[i].icon != null ? songs[i].icon : "face");
			icon.sprTracker = t;
			icons.push(icon);
			add(icon);
		}

		scoreText = new FlxText(FlxG.width * 0.7, 5, 0, "", 32);
		scoreText.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, FlxTextAlign.RIGHT);
		scoreBG = new FlxSprite(scoreText.x - 6, 0).makeGraphic(1, 66, FlxColor.BLACK);
		scoreBG.alpha = 0.6;
		add(scoreBG);
		diffText = new FlxText(scoreText.x, scoreText.y + 36, 0, "NORMAL", 24);
		diffText.font = scoreText.font;
		add(diffText);
		add(scoreText);
		if (songs.length == 0) {
			var empty = new FlxText(0, FlxG.height / 2, FlxG.width, Lang.get("freeplay.empty", "NO SONGLIST YET"), 32);
			empty.alignment = CENTER;
			add(empty);
		}
		changeSelection(0);
	}

	function changeSelection(c:Int):Void {
		if (songs.length == 0)
			return;
		if (c != 0)
			FlxG.sound.play(Paths.sfx("menu/scroll"), 0.4);
		curSelected = (curSelected + c + songs.length) % songs.length;
		refreshDiff(0);
		if (useColors) {
			var target:Int = songs[curSelected].color != null ? songs[curSelected].color : 0xFF4965FF;
			if (colorTween != null)
				colorTween.cancel();
			colorTween = FlxTween.color(bg, 0.4, bg.color, target);
		}
		var n = 0;
		for (item in grpSongs.members) {
			item.targetY = n - curSelected;
			n++;
			item.alpha = item.targetY == 0 ? 1 : 0.6;
		}
		for (i in 0...icons.length)
			icons[i].alpha = i == curSelected ? 1 : 0.6;
	}
	function refreshDiff(c:Int):Void {
		if (songs.length == 0)
			return;
		var id:String = songs[curSelected].id;
		var diffs = Song.difficulties(id);
		var i = diffs.indexOf(PlayState.difficulty);
		if (i < 0)
			i = Std.int(Math.max(0, diffs.indexOf("normal")));
		i = (i + c + diffs.length) % diffs.length;
		PlayState.difficulty = diffs[i];
		diffText.text = diffs.length > 1 ? "< " + diffs[i].toUpperCase() : diffs[i].toUpperCase();
		intendedScore = Highscore.get(Song.scoreId(id, diffs[i]));
	}
	function accept():Void {
		if (songs.length == 0)
			return;
		if (leaving)
			return;
		leaving = true;
		FlxG.sound.play(Paths.sfx("menu/confirm"), 0.7);
		PlayState.isStoryMode = false;
		PlayState.songId = songs[curSelected].id;
		if (FlxG.sound.music != null)
			FlxG.sound.music.stop();
		TransitionSubState.go(new PlayState());
	}

	override function update(elapsed:Float):Void {
		Controls.update();
		super.update(elapsed);
		lerpScore = FlxMath.lerp(intendedScore, lerpScore, Math.exp(-elapsed * 24));
		if (Math.abs(lerpScore - intendedScore) <= 10)
			lerpScore = intendedScore;
		scoreText.text = Lang.get("freeplay.best") + Math.round(lerpScore);
		scoreText.x = FlxG.width - scoreText.width - 6;
		scoreBG.scale.x = FlxG.width - scoreText.x + 6;
		scoreBG.x = FlxG.width - scoreBG.scale.x / 2;
		diffText.x = Std.int(scoreBG.x + scoreBG.width / 2);
		diffText.x -= diffText.width / 2;

		if (leaving)
			return;
		if (Controls.next)
			changeSelection(1);
		if (Controls.prev)
			changeSelection(-1);
		if (Controls.swipeRight || Controls.back) {
			FlxG.sound.play(Paths.sfx("menu/cancel"), 0.6);
			TransitionSubState.go(new MainMenuState());
			return;
		}
		if (Controls.swipeLeft || (Controls.tap && Controls.tapY < 66 && Controls.tapX >= scoreText.x - 6)) {
			refreshDiff(1);
			return;
		}
		if (Controls.accept) {
			accept();
			return;
		}
		if (Controls.tap) {
			for (i in 0...grpSongs.members.length) {
				var it = grpSongs.members[i];
				if (Math.abs(Controls.tapY - (it.y + it.height / 2)) < 55) {
					if (i == curSelected)
						accept();
					else {
						changeSelection(i - curSelected);
					}
					break;
				}
			}
		}
	}
}

package states;

import backend.Controls;
import backend.Lang;
import backend.Options;
import backend.Paths;
import objects.Alphabet;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
class ModSelectState extends FlxState {
	var names:Array<String> = [];
	var cur:Int = 0;
	var grp:FlxTypedGroup<Alphabet>;
	var activeTxt:FlxText;
	var infoBg:FlxSprite;
	var infoTxt:FlxText;
	var leaving:Bool = false;

	// "*" nao pode ser nome de pasta no Android
	static inline var NEW_MOD:String = "*new";
	static inline var INFO_X:Float = 700;
	static inline var INFO_W:Float = 560;

	override function create():Void {
		super.create();
		if (FlxG.sound.music == null || !FlxG.sound.music.playing)
			FlxG.sound.playMusic(Paths.music("freakyMenu"), 0.7);
		var bg = new FlxSprite(0, 0, Paths.image("menus/menuDesat"));
		bg.color = 0xFF9271FD;
		bg.antialiasing = Options.antialiasing;
		add(bg);

		names = [""].concat(Paths.listMods()).concat([NEW_MOD]);
		cur = Std.int(Math.max(0, names.indexOf(Paths.currentMod())));
		grp = new FlxTypedGroup<Alphabet>();
		add(grp);
		for (i in 0...names.length) {
			var label = names[i] == "" ? "base" : (names[i] == NEW_MOD ? "new mod" : names[i]);
			var a = new Alphabet(0, 70 * i + 30, label);
			if (a.members.length == 0)
				a = new Alphabet(0, 70 * i + 30, "mod " + i);
			a.isMenuItem = true;
			a.targetY = i;
			grp.add(a);
		}

		activeTxt = new FlxText(10, 8, FlxG.width - 20, "", 24);
		activeTxt.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, FlxTextAlign.LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(activeTxt);

		infoBg = new FlxSprite(INFO_X - 10, 52).makeGraphic(Std.int(INFO_W) + 20, 4, FlxColor.BLACK);
		infoBg.origin.set(0, 0);
		infoBg.alpha = 0.6;
		add(infoBg);
		infoTxt = new FlxText(INFO_X, 58, INFO_W, "", 18);
		infoTxt.setFormat(Paths.font("vcr.ttf"), 18, FlxColor.WHITE, FlxTextAlign.LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		add(infoTxt);

		var hint = new FlxText(10, FlxG.height - 52, FlxG.width - 20, "", 18);
		hint.setFormat(Paths.font("vcr.ttf"), 18, FlxColor.WHITE, FlxTextAlign.LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		hint.text = Lang.get("mods.hint") + Paths.modsDir();
		hint.y = FlxG.height - hint.height - 6;
		add(hint);
		change(0);
	}

	function change(c:Int):Void {
		if (c != 0)
			FlxG.sound.play(Paths.sfx("menu/scroll"), 0.4);
		cur = (cur + c + names.length) % names.length;
		var n = 0;
		for (a in grp.members) {
			a.targetY = n - cur;
			a.alpha = a.targetY == 0 ? 1 : 0.6;
			n++;
		}
		var act = Paths.currentMod();
		activeTxt.text = Lang.get("mods.active") + (act == "" ? Lang.get("mods.base") : Paths.modTitle(act)) + (names.length == 2 ? Lang.get("mods.none") : "");
		showInfo(names[cur]);
	}

	function showInfo(id:String):Void {
		var t:String;
		var info = id == "" || id == NEW_MOD ? null : Paths.modInfo(id);
		if (id == NEW_MOD) {
			t = "+ New mod\nCreate an empty mod or import a .zip";
		} else if (info == null) {
			t = Lang.get("mods.baseInfo");
		} else {
			t = info.name + (info.version != "" ? "  v" + info.version : "");
			if (info.authorsWithRoles() != "")
				t += "\n" + Lang.get("mods.by") + " " + info.authorsWithRoles();
			if (info.link != "")
				t += "\n" + info.link;
			if (info.description != "")
				t += "\n\n" + info.description;
			if (info.hasMeta) {
				if (info.error != "")
					t += "\n\n" + Lang.get("mods.metaError") + " " + info.error;
			} else
				t += "\n\n" + Lang.get("mods.legacy");
			if (info.id != info.name)
				t += "\n(" + info.id + ")";
		}
		infoTxt.text = t;
		infoBg.scale.y = (infoTxt.height + 12) / 4;
	}

	function accept():Void {
		if (leaving)
			return;
		leaving = true;
		FlxG.sound.play(Paths.sfx("menu/confirm"), 0.7);
		var chosen = names[cur];
		if (chosen == NEW_MOD) {
			TransitionSubState.go(new NewModState());
			return;
		}
		if (chosen != Paths.currentMod())
			Paths.setMod(chosen);
		if (FlxG.sound.music != null)
			FlxG.sound.music.stop();
		TransitionSubState.go(new MainMenuState());
	}

	override function update(elapsed:Float):Void {
		Controls.update();
		super.update(elapsed);
		if (leaving)
			return;
		if (Controls.next || FlxG.keys.justPressed.DOWN)
			change(1);
		if (Controls.prev || FlxG.keys.justPressed.UP)
			change(-1);
		if (Controls.swipeRight || Controls.back) {
			FlxG.sound.play(Paths.sfx("menu/cancel"), 0.6);
			TransitionSubState.go(new MainMenuState());
			return;
		}
		if (Controls.swipeLeft) {
			Paths.reload();
			FlxG.resetState();
			return;
		}
		if (Controls.tap && Controls.tapX > INFO_X - 10 && Controls.tapY < infoBg.y + infoBg.scale.y * 4)
			return;
		if (Controls.accept) {
			accept();
			return;
		}
		if (Controls.tap) {
			for (i in 0...grp.members.length) {
				var it = grp.members[i];
				if (Math.abs(Controls.tapY - (it.y + it.height / 2)) < 55) {
					if (i == cur)
						accept();
					else
						change(i - cur);
					break;
				}
			}
		}
	}
}

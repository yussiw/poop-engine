package states;

import backend.Controls;
import backend.ModMaker;
import backend.Paths;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxSubState;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import openfl.events.FocusEvent;
import openfl.text.TextField;
import openfl.text.TextFieldType;
import openfl.text.TextFormat;

/** Popup por cima da lista de mods. */
class NewModSubState extends FlxSubState {
	var rows:Array<FlxText> = [];
	var actions:Array<Void->Void> = [];
	var cur:Int = 0;
	var status:FlxText;
	var zipList:Bool = false;
	var created:Bool = false;

	static inline var ROW:Float = 70;
	static var LABELS = ["Folder name", "Mod title", "Author", "Version (x.y.z)", "Description", "Homepage", "License", "API version"];
	static var DEFAULTS = ["new-mod", "New Mod", "", "1.0.0", "", "", "", "1.0.0"];

	var inputs:Array<TextField> = [];
	var captions:Array<FlxText> = [];
	var scroll:Float = 0;

	override function create():Void {
		super.create();
		var dim = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		dim.alpha = 0.6;
		add(dim);
		var panel = new FlxSprite(170, 10).makeGraphic(940, 400, 0xF0101018);
		add(panel);
		status = text(375, 18);
		showMain();
	}

	function text(y:Float, size:Int):FlxText {
		var t = new FlxText(20, y, FlxG.width - 40, "", size);
		t.setFormat(Paths.font("vcr.ttf"), size, FlxColor.WHITE, FlxTextAlign.CENTER);
		add(t);
		return t;
	}

	function clearRows():Void {
		for (r in rows) {
			remove(r, true);
			r.destroy();
		}
		rows = [];
		actions = [];
		cur = 0;
	}

	function option(label:String, action:Void->Void):Void {
		var t = text(60 + rows.length * 60, 32);
		t.text = label;
		rows.push(t);
		actions.push(action);
		highlight();
	}

	function highlight():Void
		for (i in 0...rows.length)
			rows[i].color = i == cur ? FlxColor.YELLOW : FlxColor.WHITE;

	function showMain():Void {
		clearRows();
		zipList = false;
		status.text = "";
		option("New empty mod", showForm);
		option("Import a .zip", showZips);
		option("Back", leave);
	}

	// campos nativos: um toque ja abre o teclado
	function showForm():Void {
		clearRows();
		status.text = "";
		var font = openfl.Assets.getFont(Paths.font("vcr.ttf")).fontName;
		var sc = FlxG.scaleMode.scale;
		for (i in 0...LABELS.length) {
			var caption = text(0, 20);
			caption.alignment = FlxTextAlign.LEFT;
			caption.fieldWidth = 420;
			caption.x = 200 + (i % 2) * 460;
			caption.text = LABELS[i];
			captions.push(caption);

			var tf = new TextField();
			tf.type = TextFieldType.INPUT;
			tf.defaultTextFormat = new TextFormat(font, Std.int(24 * sc.y), 0xFFFFFF);
			tf.background = true;
			tf.backgroundColor = 0x191B25;
			tf.border = true;
			tf.borderColor = 0xFFFFFF;
			tf.needsSoftKeyboard = true;
			tf.maxChars = i == 0 ? 40 : 200;
			tf.text = DEFAULTS[i];
			tf.x = caption.x * sc.x;
			tf.width = 420 * sc.x;
			tf.height = 36 * sc.y;
			tf.addEventListener(FocusEvent.FOCUS_IN, onFieldFocus);
			FlxG.game.addChild(tf);
			inputs.push(tf);
		}
		place(0);
		option("CREATE", submit);
		option("CANCEL", leave);
		for (i in 0...rows.length) {
			rows[i].fieldWidth = 300;
			rows[i].setPosition(FlxG.width / 2 - 300 + i * 300, 20);
		}
		status.y = 375;
	}

	// sobe o formulario pra o teclado nao cobrir o campo
	function onFieldFocus(e:FocusEvent):Void {
		var row = Std.int(inputs.indexOf(cast e.currentTarget) / 2);
		place(row > 1 ? (row - 1) * ROW : 0);
	}

	function place(s:Float):Void {
		scroll = s;
		for (i in 0...inputs.length) {
			var y = 80 + Std.int(i / 2) * ROW - scroll;
			captions[i].y = y;
			inputs[i].y = (y + 24) * FlxG.scaleMode.scale.y;
			captions[i].visible = inputs[i].visible = y >= 80;
		}
	}

	function submit():Void {
		var v = [for (tf in inputs) StringTools.trim(tf.text)];
		var semver = ~/^[0-9]+\.[0-9]+\.[0-9]+$/;
		if (!semver.match(v[3]) || !semver.match(v[7])) {
			status.text = "Versions must look like 1.0.0";
			return;
		}
		var meta = {
			title: v[1] == "" ? "New Mod" : v[1],
			description: v[4],
			author: v[2],
			contributors: v[2] == "" ? [] : [{name: v[2], role: "Author"}],
			homepage: v[5],
			license: v[6],
			mod_version: v[3],
			api_version: v[7]
		};
		run(function() return ModMaker.create(v[0], meta));
	}

	function removeForm():Void {
		for (tf in inputs) {
			tf.removeEventListener(FocusEvent.FOCUS_IN, onFieldFocus);
			if (tf.parent != null)
				tf.parent.removeChild(tf);
		}
		inputs = [];
		for (c in captions) {
			remove(c, true);
			c.destroy();
		}
		captions = [];
		FlxG.stage.focus = null;
	}

	override function destroy():Void {
		removeForm();
		super.destroy();
	}

	function showZips():Void {
		clearRows();
		zipList = true;
		var zips = ModMaker.zips();
		// so cabem alguns na tela
		for (z in zips.slice(0, 4))
			option(haxe.io.Path.withoutDirectory(z), function() run(function() return ModMaker.importZip(z)));
		option("Back", showMain);
		status.text = zips.length == 0 ? "No .zip found. Put it in " + ModMaker.downloadsDir() : "";
	}

	function run(job:Void->String):Void {
		try {
			var name = job();
			created = true;
			removeForm();
			clearRows();
			option("OK", leave);
			status.y = 375;
			status.text = "Created: " + Paths.modsDir() + name;
		} catch (e:Dynamic) {
			status.text = "Error: " + Std.string(e);
		}
	}

	// se criou um mod, recarrega a lista; senao so fecha o popup
	function leave():Void {
		removeForm();
		if (created)
			FlxG.resetState();
		else
			close();
	}

	override function update(elapsed:Float):Void {
		Controls.update();
		super.update(elapsed);
		if (Controls.back) {
			if (zipList)
				showMain();
			else
				leave();
			return;
		}
		// digitando: teclas e gestos nao mexem no menu, so os dois botoes
		if (inputs.length > 0) {
			if (Controls.tap && Controls.tapY < 80)
				for (i in 0...rows.length)
					if (Math.abs(Controls.tapX - (rows[i].x + 150)) < 140) {
						actions[i]();
						return;
					}
			return;
		}
		if (Controls.next || Controls.prev) {
			cur = (cur + (Controls.next ? 1 : -1) + rows.length) % rows.length;
			highlight();
		}
		if (Controls.accept) {
			actions[cur]();
			return;
		}
		if (Controls.tap)
			for (i in 0...rows.length)
				if (Math.abs(Controls.tapY - (rows[i].y + rows[i].height / 2)) < 30) {
					actions[i]();
					return;
				}
	}
}

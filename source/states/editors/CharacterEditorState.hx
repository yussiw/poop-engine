package states.editors;

import backend.Lang;

import backend.CharData;
import backend.Options;
import backend.Paths;
import objects.Character;
import states.OptionsState;
import states.TransitionSubState;
import ui.MiniUi;
import ui.EditorTheme;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.group.FlxGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import ui.MiniUi.MiniBtn;
import haxe.Json;
#if sys
import sys.io.File;
#end

class CharacterEditorState extends FlxState {
	static inline var OX:Float = 590;
	static inline var OY:Float = 200;
	static inline var PX:Float = 922;

	var ui:MiniUi;
	var ids:Array<String> = [];
	var ci:Int = 0;
	var ai:Int = 0;
	var step:Int = 1;
	var data:Dynamic;
	var ch:FlxSprite;
	var scene:FlxGroup;
	var stageBack:FlxGroup;
	var stageFront:FlxGroup;
	var prefixes:Array<String> = [];
	var info:FlxText;
	var status:FlxText;
	var dirty:Bool = false;
	var armed:Bool = false;
	var leaving:Bool = false;
	var dragging:Bool = false;
	var lx:Float = 0;
	var ly:Float = 0;
	var fx:Float = 0;
	var fy:Float = 0;

	var bChar:MiniBtn;
	var bAnim:MiniBtn;
	var bPrefix:MiniBtn;
	var bFps:MiniBtn;
	var bStep:MiniBtn;
	var bLoop:MiniBtn;
	var bScale:MiniBtn;
	var bFlip:MiniBtn;
	var bImage:MiniBtn;
	var animRows:Array<MiniBtn>;
	var animFirst:Int = 0;

	override function create():Void {
		super.create();
		EditorTheme.init();
		add(new FlxSprite(0, 0).makeGraphic(FlxG.width, FlxG.height, EditorTheme.BG));
		var h = new FlxSprite(OX - 120, OY).makeGraphic(240, 1, 0xFF66FF99);
		var v = new FlxSprite(OX, OY - 120).makeGraphic(1, 240, 0xFF66FF99);
		stageBack = new FlxGroup();
		add(stageBack);
		scene = new FlxGroup();
		add(scene);
		stageFront = new FlxGroup();
		add(stageFront);
		add(h);
		add(v);

		for (k in Paths.list("data/characters", "json"))
			ids.push(haxe.io.Path.withoutExtension(haxe.io.Path.withoutDirectory(k)));
		if (ids.length == 0)
			ids.push("bf");

		// ---------- molduras (mesma divisao da Psych: lista a esquerda, duas caixas com abas a direita) ----------
		add(EditorTheme.panel(0, 0, 250, FlxG.height));
		add(EditorTheme.panel(PX - 12, 8, FlxG.width - PX + 4, 118));
		add(EditorTheme.panel(PX - 12, 134, FlxG.width - PX + 4, 340));

		var mod = Paths.currentMod();
		add(EditorTheme.text(262, 8, 640, 13, EditorTheme.MUTED, "Character Editor  ·  Mod: " + (mod == "" ? "(base)" : mod)));
		info = EditorTheme.text(262, 656, 640, 12);
		add(info);
		status = EditorTheme.text(262, 696, 640, 12, EditorTheme.MUTED);
		add(status);

		ui = new MiniUi(this);
		var bx = PX;
		var bw = FlxG.width - PX - 16;

		function label(x:Float, y:Float, name:String, grp:Int = -1, tab:Int = 0):Void {
			var t = EditorTheme.text(x, y, 300, 12, EditorTheme.TEXT, name);
			add(t);
			if (grp >= 0)
				ui.addText(t, grp, tab);
		}

		// ---------- lista de animacoes (esquerda) ----------
		label(10, 8, "Animations");
		animRows = [];
		for (i in 0...20) {
			var n = i;
			animRows.push(ui.add(10, 30 + i * 30, 230, 28, "", function() {
				ai = animFirst + n;
				playCur();
			}));
		}

		// ---------- caixa 1 (direita, topo): Settings ----------
		ui.addTabs(bx - 12, 8, bw + 12, 22, 0, ["Settings"]);
		label(bx, 38, "Character:");
		ui.add(bx, 56, 28, 26, "<", function() loadChar(ci - 1));
		bChar = ui.add(bx + 32, 56, bw - 64, 26, "");
		ui.add(bx + bw - 28, 56, 28, 26, ">", function() loadChar(ci + 1));
		ui.add(bx, 90, (bw - 6) / 2, 26, "Save", function() save());
		ui.add(bx + (bw - 6) / 2 + 6, 90, (bw - 6) / 2, 26, "Back", leave);

		// ---------- caixa 2 (direita): Animations / Character ----------
		ui.addTabs(bx - 12, 134, bw + 12, 22, 1, ["Animations", "Character"]);
		function field(y:Float, name:String, tab:Int, less:Void->Void, more:Void->Void, rep:Bool = false):MiniBtn {
			label(bx, y, name, 1, tab);
			ui.add(bx, y + 18, 28, 26, "<", less, rep, 1, tab);
			var val = ui.add(bx + 32, y + 18, bw - 64, 26, "", null, false, 1, tab);
			ui.add(bx + bw - 28, y + 18, 28, 26, ">", more, rep, 1, tab);
			return val;
		}
		bAnim = field(166, "Animation:", 0, function() changeAnim(-1), function() changeAnim(1));
		bPrefix = field(214, "Prefix (frames in the atlas):", 0, function() changePrefix(-1), function() changePrefix(1));
		bFps = field(262, "Frame rate:", 0, function() changeFps(-1), function() changeFps(1), true);
		bLoop = ui.add(bx, 318, (bw - 6) / 2, 26, "", toggleLoop, false, 1, 0);
		ui.add(bx + (bw - 6) / 2 + 6, 318, (bw - 6) / 2, 26, "Play", function() playCur(), false, 1, 0);
		label(bx, 354, "Offset (drag the character or use the arrows):", 1, 0);
		var dirs = ["←", "→", "↑", "↓"];
		var dx = [-1, 1, 0, 0];
		var dy = [0, 0, -1, 1];
		var aw = (bw - 18) / 4;
		for (i in 0...4) {
			var n = i;
			ui.add(bx + i * (aw + 6), 372, aw, 26, dirs[i], function() nudge(dx[n], dy[n]), true, 1, 0);
		}
		bStep = ui.add(bx, 404, bw, 26, "", function() {
			step = step == 1 ? 5 : (step == 5 ? 10 : 1);
			refresh();
		}, false, 1, 0);

		bScale = field(166, "Scale:", 1, function() changeScale(-0.1), function() changeScale(0.1), true);
		bFlip = ui.add(bx, 222, bw, 26, "", toggleFlip, false, 1, 1);
		label(bx, 262, "Image file:", 1, 1);
		bImage = ui.add(bx, 280, bw, 26, "", null, false, 1, 1);
		ui.add(bx, 318, bw, 26, "Delete character…", function() deleteHint(), false, 1, 1);
		var forms:Array<{t:String, f:Void->Void}> = [
			{t: "New character", f: newCharForm}, {t: "Edit properties", f: propsForm},
			{t: "New animation", f: function() animForm(true)}, {t: "Edit animation", f: function() animForm(false)},
			{t: "Delete animation", f: deleteAnim}
		];
		for (i in 0...forms.length)
			ui.add(bx, 358 + i * 32, bw, 28, forms[i].t, forms[i].f, false, 1, 1);
		ui.setTab(1, 0);

		loadChar(Std.int(Math.max(0, ids.indexOf("bf"))));
		setStatus(Lang.tr("Arraste o personagem na tela ou use os botoes para ajustar o offset. No PC: setas, Q/E.", "Drag the character or use the buttons to adjust the offset. On PC: arrows, Q/E."));
	}

	function curAnim():Dynamic {
		var anims:Array<Dynamic> = data.anims;
		if (anims == null || anims.length == 0)
			return null;
		ai = ((ai % anims.length) + anims.length) % anims.length;
		return anims[ai];
	}

	function loadChar(i:Int):Void {
		if (dirty && !armed) {
			armed = true;
			setStatus(Lang.tr("ALTERACOES NAO SALVAS neste personagem! Toque de novo para descartar.", "UNSAVED CHANGES on this character! Tap again to discard."), true);
			return;
		}
		ci = ((i % ids.length) + ids.length) % ids.length;
		var d:Dynamic = CharData.load(ids[ci]);
		if (d == null)
			d = {image: "characters/bf", anims: []};
		data = Json.parse(Json.stringify(d));
		if (data.anims == null)
			data.anims = [];
		ai = 0;
		dirty = false;
		armed = false;
		buildSprite();
	}

	/** Stage default, posicionado em relacao ao lugar do bf ou do oponente. */
	function buildStage():Void {
		for (g in [stageBack, stageFront]) {
			for (s in g.members)
				if (s != null)
					s.destroy();
			g.clear();
		}
		var stage:Dynamic = Paths.json("data/stages/default.json");
		if (stage == null)
			return;
		var pos:Array<Float> = StringTools.startsWith(ids[ci], "bf") ? stage.bf : stage.dad;
		var objs:Array<Dynamic> = stage.objects;
		for (o in objs) {
			var img = Paths.image(o.image);
			if (img == null)
				continue;
			var s = new FlxSprite(0, 0, img);
			if (o.scale != null) {
				s.scale.set(o.scale, o.scale);
				s.updateHitbox();
			}
			s.setPosition(o.x - pos[0] + OX, o.y - pos[1] + OY);
			s.antialiasing = Options.antialiasing;
			(o.front == true ? stageFront : stageBack).add(s);
		}
	}

	function buildSprite():Void {
		buildStage();
		if (ch != null) {
			scene.remove(ch, true);
			ch.destroy();
		}
		ch = new FlxSprite(OX, OY);
		prefixes = [];
		var fr = Paths.sparrow(data.image);
		if (fr != null) {
			ch.frames = fr;
			var seen = new Map<String, Bool>();
			var re = ~/[0-9]+$/;
			for (f in fr.frames) {
				var p = re.replace(f.name, "");
				if (!seen.exists(p)) {
					seen.set(p, true);
					prefixes.push(p);
				}
			}
			prefixes.sort(function(a, b) return a < b ? -1 : (a > b ? 1 : 0));
		} else
			setStatus(Lang.tr("Atlas nao encontrado: ", "Atlas not found: ") + data.image, true);
		ch.antialiasing = Options.antialiasing;
		scene.add(ch);
		rebuildAnims();
	}

	function rebuildAnims():Void {
		ch.animation.destroyAnimations();
		var anims:Array<Dynamic> = data.anims;
		for (a in anims) {
			var fps:Int = a.fps != null ? a.fps : 24;
			var loop:Bool = a.loop == true;
			if (a.indices != null)
				ch.animation.addByIndices(a.name, a.prefix, a.indices, "", fps, loop);
			else
				ch.animation.addByPrefix(a.name, a.prefix, fps, loop);
		}
		var sc:Float = data.scale != null ? data.scale : 1;
		ch.scale.set(sc, sc);
		ch.updateHitbox();
		ch.flipX = data.flipX == true;
		playCur();
	}

	function playCur():Void {
		var a = curAnim();
		if (a != null && ch.animation.exists(a.name))
			ch.animation.play(a.name, true);
		applyOffset();
		refresh();
	}

	function applyOffset():Void {
		var a = curAnim();
		if (a == null) {
			ch.offset.set(0, 0);
			return;
		}
		var o:Array<Float> = a.offsets != null ? a.offsets : [0, 0];
		ch.offset.set(o[0], o[1]);
	}

	function shift(dx:Float, dy:Float):Void {
		var a = curAnim();
		if (a == null)
			return;
		var o:Array<Float> = a.offsets != null ? a.offsets : [0, 0];
		a.offsets = [Math.round(o[0] - dx), Math.round(o[1] - dy)];
		dirty = true;
		armed = false;
		applyOffset();
		refresh();
	}

	function nudge(sx:Int, sy:Int):Void
		shift(sx * step, sy * step);

	function changeAnim(d:Int):Void {
		ai += d;
		curAnim();
		playCur();
	}

	function changePrefix(d:Int):Void {
		var a = curAnim();
		if (a == null || prefixes.length == 0)
			return;
		var j = prefixes.indexOf(a.prefix);
		j = ((j + d) % prefixes.length + prefixes.length) % prefixes.length;
		a.prefix = prefixes[j];
		touched();
		rebuildAnims();
	}

	function changeFps(d:Int):Void {
		var a = curAnim();
		if (a == null)
			return;
		var f:Int = a.fps != null ? a.fps : 24;
		a.fps = Std.int(Math.max(1, Math.min(120, f + d)));
		touched();
		rebuildAnims();
	}

	function toggleLoop():Void {
		var a = curAnim();
		if (a == null)
			return;
		a.loop = a.loop != true;
		touched();
		rebuildAnims();
	}

	function changeScale(d:Float):Void {
		var s:Float = data.scale != null ? data.scale : 1;
		data.scale = Math.max(0.1, Math.round((s + d) * 100) / 100);
		touched();
		rebuildAnims();
	}

	function toggleFlip():Void {
		data.flipX = data.flipX != true;
		touched();
		rebuildAnims();
	}

	function touched():Void {
		dirty = true;
		armed = false;
	}

	function deleteHint():Void
		setStatus(Lang.tr("Para apagar um personagem, remova data/characters/", "To delete a character, remove data/characters/") + ids[ci] + Lang.tr(".json do seu mod.", ".json from your mod."));

	function newCharForm():Void {
		if (dirty) {
			setStatus(Lang.tr("Salve o personagem atual antes de criar outro.", "Save the current character before creating another."), true);
			return;
		}
		openSubState(new FormSubState(["Character id", "Image (inside images/)", "Icon"], ["", "characters/", "face"], function(v) {
			if (!~/^[A-Za-z0-9_-]+$/.match(v[0]) || ids.indexOf(v[0]) >= 0)
				return "Use a new id: letters, numbers, - or _";
			if (!Paths.exists('images/${v[1]}.png') || !Paths.exists('images/${v[1]}.xml'))
				return "Needs the .png and .xml in images/";
			ids.push(v[0]);
			ci = ids.length - 1;
			data = {image: v[1], icon: v[2], anims: []};
			ai = 0;
			touched();
			buildSprite();
			refresh();
			return null;
		}));
	}

	function propsForm():Void {
		var c:Array<Int> = data.healthColor != null ? data.healthColor : [255, 0, 0];
		var hex = StringTools.hex(c[0], 2) + StringTools.hex(c[1], 2) + StringTools.hex(c[2], 2);
		openSubState(new FormSubState(["Image (inside images/)", "Icon", "Health color (RRGGBB)", "Sing steps", "Scale"], [
			data.image, data.icon != null ? data.icon : "face", hex, Std.string(data.singSteps != null ? data.singSteps : 4),
			Std.string(data.scale != null ? data.scale : 1)
		], function(v) {
			var steps = Std.parseFloat(v[3]);
			var sc = Std.parseFloat(v[4]);
			if (!~/^#?[0-9A-Fa-f]{6}$/.match(v[2]) || !(steps > 0) || !(sc > 0))
				return "Check color, sing steps and scale";
			if (data.atlas == null && !Paths.exists('images/${v[0]}.png'))
				return 'Not found: images/${v[0]}.png';
			var h = StringTools.replace(v[2], "#", "");
			if (data.atlas == null)
				data.image = v[0];
			data.icon = v[1];
			data.healthColor = [for (i in 0...3) Std.parseInt("0x" + h.substr(i * 2, 2))];
			data.singSteps = steps;
			data.scale = sc;
			touched();
			buildSprite();
			refresh();
			return null;
		}));
	}

	function animForm(isNew:Bool):Void {
		var a:Dynamic = isNew ? {name: "", prefix: prefixes.length > 0 ? prefixes[0] : "", fps: 24, offsets: [0, 0]} : curAnim();
		if (a == null) {
			setStatus(Lang.tr("Crie uma animacao primeiro.", "Create an animation first."), true);
			return;
		}
		var o:Array<Float> = a.offsets != null ? a.offsets : [0, 0];
		var ind:Array<Int> = a.indices;
		openSubState(new FormSubState(["Name (idle, singLEFT...)", "Prefix in the XML", "FPS", "Indices (0,1,2 or empty)", "Offset X", "Offset Y"], [
			a.name, a.prefix, Std.string(a.fps != null ? a.fps : 24), ind == null ? "" : ind.join(","), Std.string(o[0]), Std.string(o[1])
		], function(v) {
			var fps = Std.parseInt(v[2]);
			var x = Std.parseFloat(v[4]);
			var y = Std.parseFloat(v[5]);
			if (v[0] == "" || v[1] == "" || fps == null || fps < 1 || Math.isNaN(x) || Math.isNaN(y))
				return "Fill name, prefix, FPS and offsets";
			var list:Array<Null<Int>> = v[3] == "" ? [] : [for (n in v[3].split(",")) Std.parseInt(StringTools.trim(n))];
			if (list.indexOf(null) >= 0)
				return "Indices must be numbers";
			var anims:Array<Dynamic> = data.anims;
			for (other in anims)
				if (other != a && other.name == v[0])
					return "That name already exists";
			a.name = v[0];
			a.prefix = v[1];
			a.fps = fps;
			a.offsets = [x, y];
			if (list.length > 0)
				a.indices = list;
			else
				Reflect.deleteField(a, "indices");
			if (isNew) {
				anims.push(a);
				ai = anims.length - 1;
			}
			touched();
			rebuildAnims();
			refresh();
			return null;
		}));
	}

	function deleteAnim():Void {
		var a = curAnim();
		if (a == null)
			return;
		openSubState(new FormSubState(['Type ${a.name} to delete it'], [""], function(v) {
			if (v[0] != a.name)
				return "Name does not match";
			data.anims.remove(a);
			ai = 0;
			touched();
			rebuildAnims();
			refresh();
			return null;
		}));
	}

	function refresh():Void {
		var a = curAnim();
		var anims:Array<Dynamic> = data.anims;
		animFirst = Std.int(Math.max(0, ai - animRows.length + 1));
		for (i in 0...animRows.length) {
			var row = animRows[i];
			var n = animFirst + i;
			row.ui.hidden = anims == null || n >= anims.length;
			if (!row.ui.hidden) {
				var ro:Array<Float> = anims[n].offsets != null ? anims[n].offsets : [0, 0];
				ui.setLabel(row, Std.string(anims[n].name) + "   " + ro[0] + ", " + ro[1]);
				EditorTheme.setKind(row.ui, n == ai ? "active" : "");
			}
		}
		ui.setLabel(bChar, ids[ci] + (dirty ? " *" : ""));
		ui.setLabel(bAnim, a == null ? "(no anim)" : a.name + " " + (ai + 1) + "/" + anims.length);
		ui.setLabel(bPrefix, a == null ? "-" : Std.string(a.prefix));
		ui.setLabel(bFps, a == null ? "-" : "fps " + (a.fps != null ? a.fps : 24));
		ui.setLabel(bStep, "Step: " + step + " px  (tap to change)");
		ui.setLabel(bImage, Std.string(data.image));
		ui.setLabel(bLoop, a != null && a.loop == true ? "Loop: on" : "Loop: off");
		var sc:Float = data.scale != null ? data.scale : 1;
		ui.setLabel(bScale, "scale " + sc);
		ui.setLabel(bFlip, data.flipX == true ? "Flip X: on" : "Flip X: off");
		var o:Array<Float> = a != null && a.offsets != null ? a.offsets : [0, 0];
		info.text = ids[ci] + " | " + data.image + "\n" + (a == null ? "" : a.name + " | prefix: " + a.prefix) + "\noffset: " + o[0] + ", " + o[1];
	}

	function setStatus(msg:String, err:Bool = false):Void {
		status.text = msg;
		status.color = err ? EditorTheme.DANGER : EditorTheme.MUTED;
	}

	function save():Bool {
		#if sys
		var mod = Paths.currentMod();
		if (mod == "" || !Paths.externalReady) {
			setStatus(Lang.tr("Escolha um MOD antes de salvar (menu principal: deslize pra esquerda). A base nao e alterada.", "Choose a MOD before saving (main menu: swipe left). Base files are not changed."), true);
			return false;
		}
		try {
			var dir = Paths.modsDir() + mod + "/data/characters/";
			if (!Paths.ensureDir(dir))
				throw "could not create " + dir;
			File.saveContent(dir + ids[ci] + ".json", Json.stringify(data, null, " "));
			dirty = false;
			armed = false;
			refresh();
			setStatus(Lang.tr("Salvo! ", "Saved! ") + dir + ids[ci] + ".json");
			return true;
		} catch (e:Dynamic) {
			setStatus(Lang.tr("ERRO ao salvar: ", "ERROR while saving: ") + Std.string(e), true);
			return false;
		}
		#else
		return false;
		#end
	}

	function leave():Void {
		if (leaving)
			return;
		if (dirty && !armed) {
			armed = true;
			setStatus(Lang.tr("ALTERACOES NAO SALVAS! Toque em Voltar de novo pra sair sem salvar.", "UNSAVED CHANGES! Tap Back again to leave without saving."), true);
			return;
		}
		leaving = true;
		TransitionSubState.go(new states.MainMenuState());
	}

	override function destroy():Void {
		EditorTheme.release();
		super.destroy();
	}

	override function update(elapsed:Float):Void {
		super.update(elapsed);
		if (leaving)
			return;
		ui.update(elapsed);

		if (ui.just && !ui.hitBtn && ui.px > 260 && ui.px < PX - 16 && ui.py > 30) {
			dragging = true;
			lx = ui.px;
			ly = ui.py;
			fx = 0;
			fy = 0;
		}
		if (!ui.down)
			dragging = false;
		if (dragging && ui.down) {
			fx += ui.px - lx;
			fy += ui.py - ly;
			lx = ui.px;
			ly = ui.py;
			var ix = Std.int(fx);
			var iy = Std.int(fy);
			if (ix != 0 || iy != 0) {
				fx -= ix;
				fy -= iy;
				shift(ix, iy);
			}
		}

		var k = FlxG.keys.justPressed;
		if (k.LEFT)
			nudge(-1, 0);
		if (k.RIGHT)
			nudge(1, 0);
		if (k.UP)
			nudge(0, -1);
		if (k.DOWN)
			nudge(0, 1);
		if (k.Q)
			changeAnim(-1);
		if (k.E)
			changeAnim(1);
		if (k.ESCAPE)
			leave();
		#if android
		if (FlxG.android.justReleased.BACK)
			leave();
		#end
	}
}

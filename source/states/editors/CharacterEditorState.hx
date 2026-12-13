package states.editors;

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
	static inline var OX:Float = 610;
	static inline var OY:Float = 330;
	static inline var PX:Float = 1000;

	var ui:MiniUi;
	var ids:Array<String> = [];
	var ci:Int = 0;
	var ai:Int = 0;
	var step:Int = 1;
	var data:Dynamic;
	var ch:FlxSprite;
	var scene:FlxGroup;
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
	var animRows:Array<MiniBtn>;
	var animFirst:Int = 0;

	override function create():Void {
		super.create();
		EditorTheme.init();
		add(new FlxSprite(0, 0).makeGraphic(FlxG.width, FlxG.height, EditorTheme.BG));
		var h = new FlxSprite(OX - 120, OY).makeGraphic(240, 1, 0xFF66FF99);
		var v = new FlxSprite(OX, OY - 120).makeGraphic(1, 240, 0xFF66FF99);
		add(h);
		add(v);
		scene = new FlxGroup();
		add(scene);
		add(EditorTheme.panel(0, 36, 240, 658));
		add(EditorTheme.panel(PX - 10, 36, FlxG.width - PX + 10, 658));

		for (k in Paths.list("data/characters", "json"))
			ids.push(haxe.io.Path.withoutExtension(haxe.io.Path.withoutDirectory(k)));
		if (ids.length == 0)
			ids.push("bf");

		var mod = Paths.currentMod();
		add(EditorTheme.text(400, 10, 580, 13, EditorTheme.MUTED, "Character Editor  ·  Mod: " + (mod == "" ? "(base)" : mod)));
		info = EditorTheme.text(252, 660, 730, 12);
		add(info);
		status = EditorTheme.text(8, 701, 1260, 12, EditorTheme.MUTED);
		add(status);

		ui = new MiniUi(this);
		var x0 = PX;
		function section(x:Float, y:Float, name:String)
			add(EditorTheme.text(x, y, 220, 11, EditorTheme.MUTED, name));

		// barra de ferramentas
		ui.add(8, 6, 60, 24, "Back", leave);
		ui.add(72, 6, 60, 24, "Save", function() save());
		ui.add(144, 6, 60, 24, "Play", function() playCur());
		bLoop = ui.add(208, 6, 90, 24, "", toggleLoop);

		// esquerda: personagem e lista de animacoes
		section(8, 44, "CHARACTER");
		ui.add(8, 60, 24, 24, "<", function() loadChar(ci - 1));
		bChar = ui.add(36, 60, 168, 24, "");
		ui.add(208, 60, 24, 24, ">", function() loadChar(ci + 1));
		section(8, 94, "ANIMATIONS");
		animRows = [];
		for (i in 0...20) {
			var n = i;
			animRows.push(ui.add(8, 110 + i * 28, 224, 26, "", function() {
				ai = animFirst + n;
				playCur();
			}));
		}

		// direita: propriedades
		function field(y:Float, name:String, less:Void->Void, more:Void->Void, rep:Bool = false):MiniBtn {
			section(x0, y, name);
			ui.add(x0, y + 16, 28, 24, "‹", less, rep);
			var v = ui.add(x0 + 32, y + 16, 208, 24, "");
			ui.add(x0 + 244, y + 16, 28, 24, "›", more, rep);
			return v;
		}
		bAnim = field(44, "ANIMATION", function() changeAnim(-1), function() changeAnim(1));
		bPrefix = field(90, "PREFIX", function() changePrefix(-1), function() changePrefix(1));
		bFps = field(136, "FRAME RATE", function() changeFps(-1), function() changeFps(1), true);
		section(x0, 190, "OFFSET");
		var dirs = ["←", "→", "↑", "↓"];
		var dx = [-1, 1, 0, 0];
		var dy = [0, 0, -1, 1];
		for (i in 0...4) {
			var n = i;
			ui.add(x0 + i * 69, 206, 65, 24, dirs[i], function() nudge(dx[n], dy[n]), true);
		}
		bStep = ui.add(x0, 234, 272, 24, "", function() {
			step = step == 1 ? 5 : (step == 5 ? 10 : 1);
			refresh();
		});
		bScale = field(270, "SCALE", function() changeScale(-0.1), function() changeScale(0.1), true);
		bFlip = ui.add(x0, 318, 272, 24, "", toggleFlip);
		ui.add(x0, 362, 272, 24, "Delete character…", function() deleteHint());

		loadChar(Std.int(Math.max(0, ids.indexOf("bf"))));
		setStatus("Arraste o personagem na tela ou use os botoes para ajustar o offset. No PC: setas, Q/E.");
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
			setStatus("ALTERACOES NAO SALVAS neste personagem! Toque de novo para descartar.", true);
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

	function buildSprite():Void {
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
			setStatus("Atlas nao encontrado: " + data.image, true);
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
		setStatus("Para apagar um personagem, remova data/characters/" + ids[ci] + ".json do seu mod.");

	function refresh():Void {
		var a = curAnim();
		var anims:Array<Dynamic> = data.anims;
		animFirst = Std.int(Math.max(0, ai - animRows.length + 1));
		for (i in 0...animRows.length) {
			var row = animRows[i];
			var n = animFirst + i;
			row.ui.hidden = anims == null || n >= anims.length;
			if (!row.ui.hidden) {
				ui.setLabel(row, Std.string(anims[n].name));
				EditorTheme.setKind(row.ui, n == ai ? "active" : "");
			}
		}
		ui.setLabel(bChar, ids[ci] + (dirty ? " *" : ""));
		ui.setLabel(bAnim, a == null ? "(no anim)" : a.name + " " + (ai + 1) + "/" + anims.length);
		ui.setLabel(bPrefix, a == null ? "-" : Std.string(a.prefix));
		ui.setLabel(bFps, a == null ? "-" : "fps " + (a.fps != null ? a.fps : 24));
		ui.setLabel(bStep, "step " + step);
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
			setStatus("Escolha um MOD antes de salvar (menu principal: deslize pra esquerda). A base nao e alterada.", true);
			return false;
		}
		try {
			var dir = Paths.modsDir() + mod + "/data/characters/";
			if (!Paths.ensureDir(dir))
				throw "nao consegui criar " + dir;
			File.saveContent(dir + ids[ci] + ".json", Json.stringify(data, null, " "));
			dirty = false;
			armed = false;
			refresh();
			setStatus("Salvo! " + dir + ids[ci] + ".json");
			return true;
		} catch (e:Dynamic) {
			setStatus("ERRO ao salvar: " + Std.string(e), true);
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
			setStatus("ALTERACOES NAO SALVAS! Toque em Voltar de novo pra sair sem salvar.", true);
			return;
		}
		leaving = true;
		TransitionSubState.go(new OptionsState());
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

		if (ui.just && !ui.hitBtn && ui.px > 240 && ui.px < PX - 14 && ui.py > 36) {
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

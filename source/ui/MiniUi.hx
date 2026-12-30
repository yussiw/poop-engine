package ui;

import backend.Paths;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxState;
import haxe.ui.components.Button;

typedef MiniBtn = {
	var ui:Button;
	var x:Float;
	var y:Float;
	var w:Float;
	var h:Float;
	var cb:Void->Void;
	var rep:Bool;
	var fs:Int;
	var grp:Int;
	var tab:Int;
}

typedef MiniTabText = {t:FlxSprite, grp:Int, tab:Int};

class MiniUi {
	public var px:Float = 0;
	public var py:Float = 0;
	public var down:Bool = false;
	public var just:Bool = false;
	public var hitBtn:Bool = false;

	var state:FlxState;
	// camera fixa da interface, para o zoom do cenario nao mexer nos botoes
	public var camera:flixel.FlxCamera = null;
	var btns:Array<MiniBtn> = [];
	var held:MiniBtn = null;
	var holdT:Float = 0;
	var repT:Float = 0;
	var tabSel:Array<Int> = [];
	var tabHeads:Array<Array<MiniBtn>> = [];
	var tabTexts:Array<MiniTabText> = [];

	public function new(state:FlxState) {
		this.state = state;
	}

	public function add(x:Float, y:Float, w:Float, h:Float, label:String, ?cb:Void->Void, rep:Bool = false, grp:Int = -1, tab:Int = 0):MiniBtn {
		var fs = EditorTheme.fontSize(Std.int(Math.min(16, h * 0.47)));
		var button = EditorTheme.button(x, y, w, h, "", fs);
		// sem callback = so mostra um valor
		if (cb == null)
			EditorTheme.setKind(button, "muted");
		if (camera != null)
			button.cameras = [camera];
		state.add(button);
		var b:MiniBtn = {
			ui: button,
			x: x,
			y: y,
			w: w,
			h: h,
			cb: cb,
			rep: rep,
			fs: fs,
			grp: grp,
			tab: tab
		};
		btns.push(b);
		setLabel(b, label);
		if (grp >= 0 && grp < tabSel.length)
			button.hidden = tabSel[grp] != tab;
		return b;
	}

	/** Abas estilo Psych: cria os botoes das abas do grupo grp. Botoes/textos com (grp, tab) so aparecem na aba escolhida. */
	public function addTabs(x:Float, y:Float, w:Float, h:Float, grp:Int, names:Array<String>):Void {
		while (tabSel.length <= grp) {
			tabSel.push(0);
			tabHeads.push([]);
		}
		var tw = Math.floor(w / names.length);
		for (i in 0...names.length) {
			var t = i;
			tabHeads[grp].push(add(x + i * tw, y, tw - 2, h, names[i], function() setTab(grp, t)));
		}
		applyTabs();
	}

	public function setTab(grp:Int, t:Int):Void {
		tabSel[grp] = t;
		applyTabs();
	}

	public function addText(t:FlxSprite, grp:Int, tab:Int):Void {
		tabTexts.push({t: t, grp: grp, tab: tab});
		applyTabs();
	}

	function applyTabs():Void {
		for (b in btns)
			if (b.grp >= 0 && b.grp < tabSel.length)
				b.ui.hidden = tabSel[b.grp] != b.tab;
		for (g in 0...tabHeads.length)
			for (i in 0...tabHeads[g].length)
				EditorTheme.setKind(tabHeads[g][i].ui, tabSel[g] == i ? "active" : "muted");
		for (t in tabTexts)
			if (t.grp < tabSel.length)
				t.t.visible = tabSel[t.grp] == t.tab;
	}

	public function setLabel(b:MiniBtn, label:String):Void
		EditorTheme.setText(b.ui, label);

	function read():Void {
		just = false;
		down = false;
		for (t in FlxG.touches.list) {
			if (t.pressed) {
				down = true;
				px = t.x;
				py = t.y;
				if (t.justPressed)
					just = true;
			}
		}
		#if !mobile
		if (FlxG.mouse.pressed) {
			down = true;
			px = FlxG.mouse.x;
			py = FlxG.mouse.y;
			if (FlxG.mouse.justPressed)
				just = true;
		}
		#end
	}

	public function update(elapsed:Float):Void {
		// o haxeui pode trocar a camera dos botoes, entao corrige aqui
		if (camera != null)
			for (b in btns)
				if (b.ui.cameras == null || b.ui.cameras[0] != camera)
					b.ui.cameras = [camera];

		read();
		if (just) {
			hitBtn = false;
			for (b in btns) {
				if (!b.ui.hidden && px >= b.x && px <= b.x + b.w && py >= b.y && py <= b.y + b.h) {
					hitBtn = true;
					if (b.cb != null) {
						held = b;
						holdT = 0;
						repT = 0;
						b.ui.opacity = 0.65;
						FlxG.sound.play(Paths.sfx("menu/scroll"), 0.3);
						b.cb();
					}
					break;
				}
			}
		}
		if (!down) {
			if (held != null)
				held.ui.opacity = 1;
			held = null;
			hitBtn = false;
			return;
		}
		if (held != null && held.rep) {
			holdT += elapsed;
			if (holdT > 0.35) {
				repT += elapsed;
				while (repT > 0.06) {
					repT -= 0.06;
					held.cb();
				}
			}
		}
	}
}
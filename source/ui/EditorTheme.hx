package ui;

import backend.Options;
import backend.Paths;
import flixel.FlxSprite;
import flixel.system.FlxAssets;
import flixel.text.FlxText;
import haxe.ui.Toolkit;
import haxe.ui.components.Button;
import haxe.ui.containers.Box;

/** Visual unico de todos os editores (HaxeUI). Mude as cores aqui e todos mudam juntos. */
class EditorTheme {
	public static inline var BG:Int = 0xFF252728;
	public static inline var TEXT:Int = 0xFFFFFFFF;
	public static inline var MUTED:Int = 0xFFAAAAAA;
	public static inline var DANGER:Int = 0xFFFF7B72;
	public static inline var ACCENT:Int = 0xFFFFFFFF;
	public static inline var LINE:Int = 0xFF000000;

	/** Fonte pixel so funciona nitida em 8, 16, 24... */
	public static function fontSize(size:Int):Int
		return size < 10 ? 8 : (size < 20 ? 16 : 24);

	/** Fonte exclusiva dos componentes HaxeUI: 5 pontos menor que a escala normal. */
	public static function uiFontSize(size:Int):Int
		return Std.int(Math.max(8, fontSize(size) - 5));

	static var ready:Bool = false;

	// so ajustes minimos: o resto vem do tema dark nativo do HaxeUI
	static var CSS:String = "
		.ed-btn { padding: 0px; }
		.ed-primary, .ed-active, .ed-toggled { border-color: #407dbf; color: #7ec1ff; }
		.ed-danger { color: #ff7b72; }
		.ed-muted { color: #999999; }
		.ed-panel { background-color: #2c2f30; border: 1px solid #181a1b; }
	";

	/** Chame no inicio do create() de cada editor, antes de criar qualquer coisa. */
	public static function init():Void {
		// textos e cantos arredondados sem serrilhado
		FlxSprite.defaultAntialiasing = false;
		if (ready)
			return;
		ready = true;
		Toolkit.scale = 1;
		Toolkit.scale = 1;
		Toolkit.theme = "dark";
		Toolkit.init();
		Toolkit.styleSheet.parse(CSS);
	}

	/** Chame no destroy() pra nao afetar o resto do jogo. */
	public static function release():Void
		FlxSprite.defaultAntialiasing = false;

	public static function button(x:Float, y:Float, w:Float, h:Float, label:String, size:Int):Button {
		var b = new Button();
		b.left = x;
		b.top = y;
		b.width = w;
		b.height = h;
		b.text = label;
		b.allowFocus = false;
		b.styleNames = "ed-btn";
		b.customStyle.fontName = FlxAssets.FONT_DEFAULT;
		b.customStyle.fontSize = uiFontSize(size);
		b.invalidateComponentStyle();
		return b;
	}

	/** kind: "", "primary", "danger", "active", "muted", "toggled" */
	public static function setKind(b:Button, kind:String):Void {
		var names = kind == "" ? "ed-btn" : "ed-btn ed-" + kind;
		if (b.styleNames != names)
			b.styleNames = names;
	}

	public static function panel(x:Float, y:Float, w:Float, h:Float):Box {
		var p = new Box();
		p.left = x;
		p.top = y;
		p.width = w;
		p.height = h;
		p.styleNames = "ed-panel";
		return p;
	}

	public static function text(x:Float, y:Float, w:Float, size:Int, color:Int = TEXT, content:String = ""):FlxText {
		var t = new FlxText(x, y, w, content, size);
		t.setFormat(FlxAssets.FONT_DEFAULT, fontSize(size), color);
		t.antialiasing = false;
		return t;
	}
}

package ui;

import backend.Options;
import backend.Paths;
import flixel.FlxSprite;
import flixel.text.FlxText;
import haxe.ui.Toolkit;
import haxe.ui.components.Button;
import haxe.ui.containers.Box;

/** Visual unico de todos os editores (HaxeUI). Mude as cores aqui e todos mudam juntos. */
class EditorTheme {
	public static inline var BG:Int = 0xFF303030;
	public static inline var TEXT:Int = 0xFFFFFFFF;
	public static inline var MUTED:Int = 0xFFAAAAAA;
	public static inline var DANGER:Int = 0xFFFF7B72;
	public static inline var ACCENT:Int = 0xFFFFFFFF;
	public static inline var LINE:Int = 0xFF000000;

	static var ready:Bool = false;

	static var CSS:String = "
		.ed-btn { background-color: #aaaaaa; background-color-end: #aaaaaa; color: #000000; border: 1px solid #000000; border-radius: 0px; padding: 0px; }
		.ed-btn:hover { background-color: #ffffff; background-color-end: #ffffff; color: #000000; }
		.ed-btn:down { background-color: #000000; background-color-end: #000000; color: #ffffff; }
		.ed-primary, .ed-primary:hover, .ed-primary:down { background-color: #d8d8d8; background-color-end: #d8d8d8; color: #000000; border-color: #ffffff; }
		.ed-active, .ed-active:hover, .ed-active:down, .ed-toggled, .ed-toggled:hover, .ed-toggled:down { background-color: #ffffff; background-color-end: #ffffff; color: #000000; }
		.ed-muted, .ed-muted:hover, .ed-muted:down { background-color: #1c1c1c; background-color-end: #1c1c1c; color: #ffffff; }
		.ed-danger, .ed-danger:hover, .ed-danger:down { background-color: #cc2222; background-color-end: #cc2222; color: #ffffff; }
		.ed-panel { background-color: #000000; background-opacity: 0.6; border: 1px solid #000000; border-radius: 0px; }
	";

	/** Chame no inicio do create() de cada editor, antes de criar qualquer coisa. */
	public static function init():Void {
		// textos e cantos arredondados sem serrilhado
		FlxSprite.defaultAntialiasing = Options.antialiasing;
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
		b.customStyle.fontName = Paths.font("ui.ttf");
		b.customStyle.fontSize = size;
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
		t.setFormat(Paths.font("ui.ttf"), size, color);
		t.antialiasing = Options.antialiasing;
		return t;
	}
}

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
	public static inline var BG:Int = 0xFF101118;
	public static inline var TEXT:Int = 0xFFE8EAF0;
	public static inline var MUTED:Int = 0xFF8B90A0;
	public static inline var DANGER:Int = 0xFFFF7B72;

	static var ready:Bool = false;

	static var CSS:String = "
		.ed-btn { background-color: #272a38; background-color-end: #272a38; color: #e8eaf0; border: 1px solid #383c4f; border-radius: 5px; padding: 0px; }
		.ed-btn:hover { background-color: #323647; background-color-end: #323647; border-color: #8b6cff; }
		.ed-btn:down { background-color: #3b2f6b; background-color-end: #3b2f6b; }
		.ed-primary, .ed-primary:hover, .ed-primary:down, .ed-active, .ed-active:hover, .ed-active:down { background-color: #8b6cff; background-color-end: #8b6cff; color: #ffffff; border-color: #a78fff; }
		.ed-danger, .ed-danger:hover { color: #ff7b72; }
		.ed-muted { color: #8b90a0; }
		.ed-toggled, .ed-toggled:hover { background-color: #3b2f6b; background-color-end: #3b2f6b; border-color: #8b6cff; }
		.ed-panel { background-color: #191b25; border: 1px solid #262938; border-radius: 10px; }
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

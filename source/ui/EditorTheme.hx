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

	/** Fonte unica de todos os editores. */
	public static var font(get, never):String;

	static inline function get_font():String
		return Paths.font("ui.ttf");

	public static function fontSize(size:Int):Int
		return size;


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
		lastLabel = new haxe.ds.ObjectMap();
		meter = null;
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
		b.allowFocus = false;
		b.styleNames = "ed-btn";
		b.customStyle.fontName = font;
		b.customStyle.fontSize = fontSize(size);
		b.invalidateComponentStyle();
		setText(b, label);
		return b;
	}

	static var meter:FlxText;
	static var lastLabel:haxe.ds.ObjectMap<Button, String> = new haxe.ds.ObjectMap();

	static function textWidth(label:String, fs:Int):Float {
		if (meter == null) {
			meter = new FlxText(0, 0, 0, "", fs);
			meter.antialiasing = false;
		}
		meter.setFormat(font, fs, 0xFFFFFFFF);
		meter.text = label;
		return meter.textField.textWidth;
	}

	/** Poe o texto no botao medindo a largura real da fonte; se nao couber, corta e poe ".." no fim. */
	public static function setText(b:Button, label:String):Void {
		// medir texto é caro: só refaz quando o texto muda
		if (lastLabel.get(b) == label)
			return;
		lastLabel.set(b, label);
		var fs:Int = b.customStyle.fontSize != null ? Std.int(b.customStyle.fontSize) : 16;
		var room = b.width - 10; // folga pras bordas do botao
		if (label.length > 1 && room > 0 && textWidth(label, fs) > room) {
			while (label.length > 1 && textWidth(label + "..", fs) > room)
				label = label.substr(0, label.length - 1);
			label += "..";
		}
		if (b.text != label)
			b.text = label;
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
		t.setFormat(font, fontSize(size), color);
		t.antialiasing = false;
		return t;
	}
}

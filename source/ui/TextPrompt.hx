package ui;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.input.keyboard.FlxKey;
import flixel.text.FlxText;
import lime.system.Clipboard;
import lime.ui.KeyCode;
import lime.ui.KeyModifier;

/** Caixa de digitação pra PC e celular. Fica no topo pra não ficar atrás do teclado virtual. */
class TextPrompt extends FlxTypedGroup<FlxSprite> {
	static inline var MAX:Int = 64;

	public var isOpen(default, null):Bool = false;

	var title:FlxText;
	var input:FlxText;
	var value:String = "";
	var fresh:Bool = false; // primeira tecla substitui o texto antigo
	var done:String->Void;
	var confirm:Bool = false;
	var cancel:Bool = false;
	var hadTextInput:Bool = false;
	var muteKeys:Array<FlxKey>;
	var upKeys:Array<FlxKey>;
	var downKeys:Array<FlxKey>;

	public function new(font:String) {
		super();
		box(0, 0, FlxG.width, FlxG.height, 0xAA000000);
		box(340, 40, 600, 190, 0xFF2C2F30);
		box(360, 90, 560, 44, 0xFF111213);
		title = txt(360, 54, 560, font, 18);
		input = txt(370, 100, 540, font, 20);
		box(360, 160, 270, 48, 0xFF4A4D50);
		box(650, 160, 270, 48, 0xFF407DBF);
		txt(360, 172, 270, font, 18).text = "Cancelar";
		txt(650, 172, 270, font, 18).text = "OK";
		visible = false;
	}

	function box(x:Float, y:Float, w:Int, h:Int, color:Int):Void {
		add(new FlxSprite(x, y).makeGraphic(w, h, color));
	}

	function txt(x:Float, y:Float, w:Float, font:String, size:Int):FlxText {
		var t = new FlxText(x, y, w, "", size);
		t.setFormat(font, size, 0xFFFFFFFF, CENTER);
		add(t);
		return t;
	}

	public function open(label:String, current:String, onDone:String->Void):Void {
		if (isOpen)
			return;
		isOpen = visible = fresh = true;
		confirm = cancel = false;
		title.text = label;
		value = current;
		done = onDone;
		refresh();
		muteKeys = FlxG.sound.muteKeys;
		upKeys = FlxG.sound.volumeUpKeys;
		downKeys = FlxG.sound.volumeDownKeys;
		FlxG.sound.muteKeys = FlxG.sound.volumeUpKeys = FlxG.sound.volumeDownKeys = [];
		var win = FlxG.stage.window;
		hadTextInput = win.textInputEnabled;
		win.textInputEnabled = true;
		win.onTextInput.add(onText);
		win.onKeyDown.add(onKey);
	}

	/** Chame a cada frame enquanto isOpen. */
	public function handle(justPressed:Bool, x:Float, y:Float):Void {
		if (justPressed && y >= 160 && y < 208) {
			if (x >= 360 && x < 630)
				cancel = true;
			else if (x >= 650 && x < 920)
				confirm = true;
		} else if (justPressed && x >= 360 && x < 920 && y >= 90 && y < 134) {
			// tocar no campo reabre o teclado caso tenha sido fechado
			FlxG.stage.window.textInputEnabled = false;
			FlxG.stage.window.textInputEnabled = true;
		}
		if (confirm || cancel) {
			var ok = confirm;
			var result = StringTools.trim(value);
			var cb = done;
			close();
			if (ok)
				cb(result);
		}
	}

	public function close():Void {
		if (!isOpen)
			return;
		isOpen = visible = false;
		var win = FlxG.stage.window;
		win.onTextInput.remove(onText);
		win.onKeyDown.remove(onKey);
		win.textInputEnabled = hadTextInput;
		FlxG.sound.muteKeys = muteKeys;
		FlxG.sound.volumeUpKeys = upKeys;
		FlxG.sound.volumeDownKeys = downKeys;
		FlxG.keys.reset();
	}

	public function back():Void
		cancel = true;

	function onText(s:String):Void {
		if (fresh)
			value = "";
		fresh = false;
		value += s;
		if (value.length > MAX)
			value = value.substr(0, MAX);
		refresh();
	}

	function onKey(code:KeyCode, mod:KeyModifier):Void {
		switch (code) {
			case KeyCode.BACKSPACE:
				value = fresh ? "" : value.substr(0, value.length - 1);
				fresh = false;
				refresh();
			case KeyCode.RETURN | KeyCode.NUMPAD_ENTER:
				confirm = true;
			case KeyCode.ESCAPE:
				cancel = true;
			case KeyCode.V if (mod.ctrlKey || mod.metaKey):
				var clip = Clipboard.text;
				if (clip != null)
					onText(StringTools.replace(clip, "\n", " "));
			default:
		}
	}

	function refresh():Void
		input.text = (value.length > 44 ? "…" + value.substr(value.length - 44) : value) + "|";

	override public function destroy():Void {
		close();
		super.destroy();
	}
}

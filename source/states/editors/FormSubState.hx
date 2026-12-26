package states.editors;

import backend.Controls;
import backend.Paths;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxSubState;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import openfl.text.TextField;
import openfl.text.TextFieldType;
import openfl.text.TextFormat;

/** Popup com ate 8 campos de um toque. onOk devolve null (fecha) ou a mensagem de erro. */
class FormSubState extends FlxSubState {
	var labels:Array<String>;
	var values:Array<String>;
	var onOk:Array<String>->String;
	var fields:Array<TextField> = [];
	var cam:FlxCamera;
	var error:FlxText;

	public function new(labels:Array<String>, values:Array<String>, onOk:Array<String>->String) {
		super();
		this.labels = labels;
		this.values = values;
		this.onOk = onOk;
	}

	function put<T:FlxSprite>(s:T):T {
		s.cameras = [cam];
		add(s);
		return s;
	}

	function text(x:Float, y:Float, t:String, size:Int):FlxText {
		var f = new FlxText(x, y, 0, t, size);
		f.font = Paths.font("vcr.ttf");
		return put(f);
	}

	override function create():Void {
		super.create();
		cam = new FlxCamera();
		cam.bgColor = 0x99000000;
		FlxG.cameras.add(cam, false);
		put(new FlxSprite(170, 10).makeGraphic(940, 390, 0xFF101018));
		text(380, 22, "OK", 32);
		text(820, 22, "CANCEL", 32);
		error = text(200, 370, "", 18);
		error.color = FlxColor.RED;
		var font = openfl.Assets.getFont(Paths.font("vcr.ttf")).fontName;
		var sc = FlxG.scaleMode.scale;
		for (i in 0...labels.length) {
			var x = 200 + (i % 2) * 460;
			var y = 75 + Std.int(i / 2) * 72;
			text(x, y, labels[i], 20);
			var tf = new TextField();
			tf.type = TextFieldType.INPUT;
			tf.defaultTextFormat = new TextFormat(font, Std.int(24 * sc.y), 0xFFFFFF);
			tf.background = true;
			tf.backgroundColor = 0x191B25;
			tf.border = true;
			tf.borderColor = 0xFFFFFF;
			tf.needsSoftKeyboard = true;
			tf.text = values[i];
			tf.x = x * sc.x;
			tf.y = (y + 24) * sc.y;
			tf.width = 420 * sc.x;
			tf.height = 36 * sc.y;
			FlxG.game.addChild(tf);
			fields.push(tf);
		}
	}

	override function update(elapsed:Float):Void {
		Controls.update();
		super.update(elapsed);
		var top = Controls.tap && Controls.tapY < 70;
		if (Controls.back || (top && Controls.tapX > 780 && Controls.tapX < 980))
			close();
		else if (top && Controls.tapX > 320 && Controls.tapX < 480) {
			var msg = onOk([for (f in fields) StringTools.trim(f.text)]);
			if (msg == null)
				close();
			else
				error.text = msg;
		}
	}

	override function destroy():Void {
		for (f in fields)
			if (f.parent != null)
				f.parent.removeChild(f);
		fields = [];
		FlxG.stage.focus = null;
		if (cam != null)
			FlxG.cameras.remove(cam);
		cam = null;
		super.destroy();
	}
}

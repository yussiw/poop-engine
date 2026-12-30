package states;

import backend.Controls;
import backend.Paths;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.FlxSubState;
import flixel.util.FlxColor;
import objects.Alphabet;

/** Lista de editores: o escolhido cresce e acende. */
class EditorsSubState extends FlxSubState {
	static var ICONS:Array<String> = ["charter", "character", "stage", "scripting"];
	static var NAMES:Array<String> = ["Chart Editor", "Character Editor", "Stage Editor", "Script Editor"];

	var icons:Array<FlxSprite> = [];
	var labels:Array<Alphabet> = [];
	// posicao original de cada letra dentro da palavra
	var offsets:Array<Array<Float>> = [];
	var sizes:Array<Float> = [0.85, 0.85, 0.85, 0.85];
	var cam:FlxCamera;
	var cur:Int = 0;
	// ignora o dedo que abriu o menu ate ele sair da tela
	var waitRelease:Bool = true;

	override function create():Void {
		super.create();
		cam = new FlxCamera();
		cam.bgColor = 0xAA000000;
		FlxG.cameras.add(cam, false);
		cameras = [cam];

		for (i in 0...4) {
			var icon = new FlxSprite().loadGraphic(Paths.image("menus/editors/" + ICONS[i]));
			icon.antialiasing = backend.Options.antialiasing;
			add(icon);
			icons.push(icon);
			var label = new Alphabet(0, 0, NAMES[i]);
			add(label);
			labels.push(label);
			offsets.push([for (l in label.members) l.x - label.x]);
		}
		select(0);
	}

	function select(i:Int):Void {
		cur = (i + 4) % 4;
		FlxG.sound.play(Paths.sfx("menu/scroll"), 0.4);
	}

	// posiciona icone e letras de uma linha conforme o tamanho atual
	function layout(i:Int):Void {
		var k = sizes[i];
		var cy = 105 + i * 170;
		var alpha = i == cur ? 1 : 0.55;
		var icon = icons[i];
		icon.scale.set(k, k);
		icon.updateHitbox();
		icon.setPosition(130 - icon.width / 2, cy - icon.height / 2);
		icon.alpha = alpha;

		var letters = labels[i].members;
		for (n in 0...letters.length) {
			var l = letters[n];
			l.scale.set(k, k);
			l.updateHitbox();
			l.setPosition(225 + offsets[i][n] * k, cy - l.height / 2);
			l.alpha = alpha;
		}
	}

	function open():Void {
		var next:FlxState = switch (cur) {
			case 0: new states.editors.ChartPickState();
			case 1: new states.editors.CharacterEditorState();
			case 2: new states.editors.StageEditorState();
			default: new states.editors.HScriptPickState();
		}
		FlxG.sound.play(Paths.sfx("menu/confirm"));
		TransitionSubState.go(next);
	}

	override function update(elapsed:Float):Void {
		Controls.update();
		super.update(elapsed);
		if (TransitionSubState.busy)
			return;
		for (i in 0...4) {
			var target = i == cur ? 1.1 : 0.85;
			sizes[i] += (target - sizes[i]) * Math.min(1, elapsed * 12);
			layout(i);
		}

		if (Controls.back || Controls.swipeLeft) {
			FlxG.sound.play(Paths.sfx("menu/cancel"), 0.7);
			close();
			return;
		}
		if (waitRelease) {
			var down = false;
			#if !mobile
			down = FlxG.mouse.pressed;
			#end
			#if FLX_TOUCH
			for (t in FlxG.touches.list)
				if (t.pressed)
					down = true;
			#end
			waitRelease = down;
			return;
		}

		if (Controls.next)
			select(cur + 1);
		if (Controls.prev)
			select(cur - 1);
		if (Controls.accept)
			open();
		else if (Controls.tap) {
			// toque na parte vazia da direita fecha
			if (Controls.tapX > 900) {
				close();
				return;
			}
			var i = Std.int((Controls.tapY - 20) / 170);
			if (i >= 0 && i < 4) {
				if (i == cur)
					open();
				else
					select(i);
			}
		}
	}

	override function destroy():Void {
		if (cam != null && FlxG.cameras.list.indexOf(cam) >= 0)
			FlxG.cameras.remove(cam);
		cam = null;
		super.destroy();
	}
}

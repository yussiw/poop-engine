package objects;

import backend.Paths;

import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxMath;
import flixel.util.FlxColor;

/**
 * Item da lista de semanas (igual ao MenuItem do FNF): sobe/desce até targetY * 120 + 480,
 * pisca em ciano quando a semana é escolhida.
 * Usa images/storymenu/<id>.png; sem a imagem, escreve o nome com o Alphabet.
 */
class StoryMenuItem extends FlxSpriteGroup {
	public var targetY:Float = 0;
	public var week:FlxSprite;

	var flashing:Bool = false;
	var flashTime:Float = 0;

	public function new(x:Float, y:Float, id:String, title:String) {
		super(x, y);
		var g = Paths.exists('images/storymenu/$id.png') ? Paths.image('storymenu/$id') : null;
		if (g != null)
			week = new FlxSprite().loadGraphic(g);
		else
			week = new Alphabet(0, 0, title);
		add(week);
	}

	public function startFlashing():Void
		flashing = true;

	override function update(elapsed:Float):Void {
		super.update(elapsed);
		y = FlxMath.lerp(y, targetY * 120 + 480, 1 - Math.pow(1 - 0.17, elapsed * 60));
		if (flashing) {
			flashTime += elapsed;
			week.color = (Math.floor(flashTime / 0.05) % 2 == 1) ? 0xFF33FFFF : FlxColor.WHITE;
		}
	}
}

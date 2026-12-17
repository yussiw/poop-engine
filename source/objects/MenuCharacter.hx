package objects;

import backend.Paths;

import flixel.FlxSprite;

/**
 * Personagem do Story Mode (os 3 de cima da faixa amarela).
 * Dados em data/storymenu/menucharacters/<id>.json:
 * {image, position:[x,y], scale, idle_anim, confirm_anim, antialiasing}
 * O spritesheet fica em images/storymenu/menucharacters/<image>.png/.xml
 */
class MenuCharacter extends FlxSprite {
	public var character:String = "";
	public var hasConfirm:Bool = false;

	public function new(x:Float, y:Float) {
		super(x, y);
		antialiasing = true;
	}

	public function setCharacter(id:String):Void {
		character = id == null ? "" : id;
		hasConfirm = false;
		if (character == "") {
			visible = false;
			return;
		}
		var d:Dynamic = Paths.json('data/storymenu/menucharacters/$character.json');
		if (d == null) {
			trace('MenuCharacter nao encontrado: $character');
			visible = false;
			return;
		}
		var f = Paths.sparrow("storymenu/menucharacters/" + Std.string(d.image));
		if (f == null) {
			visible = false;
			return;
		}
		visible = true;
		frames = f;
		animation.destroyAnimations();
		var idle:String = Std.string(d.idle_anim);
		animation.addByPrefix("idle", idle, 24, true);
		if (d.confirm_anim != null && Std.string(d.confirm_anim) != idle) {
			animation.addByPrefix("confirm", Std.string(d.confirm_anim), 24, false);
			hasConfirm = animation.exists("confirm");
		}
		var s:Float = d.scale != null ? d.scale : 1;
		scale.set(s, s);
		updateHitbox();
		var p:Array<Float> = d.position != null ? d.position : [0, 0];
		offset.set(p[0], p[1]);
		antialiasing = d.antialiasing != false;
		animation.play("idle");
	}

	public function confirm():Void {
		if (hasConfirm)
			animation.play("confirm", true);
	}
}

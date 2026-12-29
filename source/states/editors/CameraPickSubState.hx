package states.editors;

import backend.Lang;

import backend.StagePoint;
import backend.Controls;
import backend.Options;
import backend.Paths;
import objects.Character;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxSubState;
import flixel.text.FlxText;
import flixel.util.FlxColor;

// Mostra o palco como o jogo mostraria; arraste pra mirar a câmera.
class CameraPickSubState extends FlxSubState {
	var stageName:String;
	var people:Array<{id:String, dx:Float, dy:Float, ?pos:String}>;
	var slot:Int;
	var startX:Float;
	var startY:Float;
	var offset:Bool;
	var startZoom:Null<Float>;
	var done:Float->Float->Void;

	var world:FlxCamera;
	var ui:FlxCamera;
	var info:FlxText;
	var baseX:Float = 0;
	var baseY:Float = 0;
	var cx:Float = 0;
	var cy:Float = 0;
	var lastX:Float = 0;
	var lastY:Float = 0;
	var dragging:Bool = false;
	var buttons:Array<{s:FlxSprite, cb:Void->Void}> = [];

	// slot >= 0: x/y são offsets do personagem. offset=true sem slot: deslocamento relativo
	public function new(stageName:String, people:Array<{id:String, dx:Float, dy:Float, ?pos:String}>, slot:Int, x:Float, y:Float, offset:Bool, zoom:Null<Float>, done:Float->Float->Void) {
		super();
		this.stageName = stageName;
		this.people = people;
		this.slot = slot;
		startX = x;
		startY = y;
		this.offset = offset;
		startZoom = zoom;
		this.done = done;
	}

	override function create():Void {
		super.create();
		world = new FlxCamera();
		world.bgColor = 0xFF101010;
		FlxG.cameras.add(world, false);
		ui = new FlxCamera();
		ui.bgColor = FlxColor.TRANSPARENT;
		FlxG.cameras.add(ui, false);

		var st:Dynamic = Paths.json('data/stages/$stageName.json');
		if (st == null)
			st = Paths.json("data/stages/default.json");
		world.zoom = startZoom != null ? startZoom : (st.zoom != null ? st.zoom : 0.9);

		var front:Array<FlxSprite> = [];
		var objs:Array<Dynamic> = st.objects;
		for (o in objs) {
			var g = Paths.image(o.image);
			if (g == null)
				continue;
			var s = new FlxSprite(o.x, o.y, g);
			var sc:Float = o.scroll != null ? o.scroll : 1;
			s.scrollFactor.set(sc, sc);
			if (o.scale != null) {
				s.scale.set(o.scale, o.scale);
				s.updateHitbox();
			}
			s.antialiasing = Options.antialiasing;
			s.cameras = [world];
			if (o.front == true)
				front.push(s);
			else
				add(s);
		}

		var oppPt = StagePoint.get(st, people[0].pos, "dad");
		var bfPt = StagePoint.get(st, people[1].pos, "bf");
		var gfPt = StagePoint.get(st, "gf", "gf");
		var ax:Float = gfPt[0];
		var ay:Float = gfPt[1];
		var chars:Array<Character> = [
			Character.create(oppPt[0], oppPt[1], people[0].id, false),
			Character.create(bfPt[0], bfPt[1], people[1].id, true)
		];
		for (i in 2...people.length) {
			var pt = StagePoint.get(st, people[i].pos, "gf");
			chars.push(Character.create(pt[0] + people[i].dx, pt[1] + people[i].dy, people[i].id, false));
		}
		var order = [for (i in 2...chars.length) i].concat([0, 1]);
		for (i in order) {
			chars[i].cameras = [world];
			add(chars[i]);
		}
		for (s in front)
			add(s);

		if (slot >= 0) {
			if (slot < chars.length) {
				var m = chars[slot].getMidpoint();
				baseX = m.x + (slot == 1 ? -100 : 150);
				baseY = m.y - 100;
			} else {
				baseX = ax + 200;
				baseY = ay + 200;
			}
		} else if (offset) {
			// posição relativa: parte do meio entre os dois personagens
			var a = chars[0].getMidpoint();
			var b = chars[1].getMidpoint();
			baseX = (a.x + b.x) / 2;
			baseY = (a.y + b.y) / 2 - 100;
		}
		cx = baseX + startX;
		cy = baseY + startY;

		// mira no centro da tela
		cross(FlxG.width / 2 - 14, FlxG.height / 2 - 1, 28, 2);
		cross(FlxG.width / 2 - 1, FlxG.height / 2 - 14, 2, 28);
		info = text(10, 10, FlxG.width - 20, 18);
		button(10, FlxG.height - 66, "Cancelar", close);
		button(180, FlxG.height - 66, "Zoom -", function() world.zoom = Math.max(0.1, world.zoom - 0.05));
		button(350, FlxG.height - 66, "Zoom +", function() world.zoom = Math.min(5, world.zoom + 0.05));
		button(FlxG.width - 170, FlxG.height - 66, "OK", function() {
			done(Math.round(slot >= 0 ? cx - baseX : cx), Math.round(slot >= 0 ? cy - baseY : cy));
			close();
		});
		apply();
	}

	function cross(x:Float, y:Float, w:Int, h:Int):Void {
		var s = new FlxSprite(x, y).makeGraphic(w, h, 0xFFFFD84D);
		s.cameras = [ui];
		add(s);
	}

	function text(x:Float, y:Float, w:Float, size:Int):FlxText {
		var t = new FlxText(x, y, w, "", size);
		t.setBorderStyle(OUTLINE, FlxColor.BLACK, 2);
		t.cameras = [ui];
		add(t);
		return t;
	}

	function button(x:Float, y:Float, label:String, cb:Void->Void):Void {
		var s = new FlxSprite(x, y).makeGraphic(160, 56, 0xCC000000);
		s.cameras = [ui];
		add(s);
		var t = text(x, y + 16, 160, 18);
		t.alignment = CENTER;
		t.text = label;
		buttons.push({s: s, cb: cb});
	}

	function apply():Void {
		world.scroll.set(cx - world.width / 2, cy - world.height / 2);
		info.text = Lang.tr("Arraste pra mirar  ·  ", "Drag to aim  ·  ") + (slot >= 0 ? "Offset X " + Math.round(cx - baseX) + "  Y " + Math.round(cy - baseY) : "X " + Math.round(cx) + "  Y " + Math.round(cy))
			+ "  ·  Zoom " + (Math.round(world.zoom * 100) / 100) + Lang.tr(" (só visualização)", " (preview only)");
	}

	override function update(elapsed:Float):Void {
		Controls.update();
		super.update(elapsed);
		if (Controls.back) {
			close();
			return;
		}
		var x = 0.0;
		var y = 0.0;
		var down = false;
		var just = false;
		for (t in FlxG.touches.list)
			if (!down && (t.pressed || t.justPressed)) {
				x = t.screenX;
				y = t.screenY;
				down = true;
				just = t.justPressed;
			}
		#if !mobile
		if (!down && FlxG.mouse.pressed) {
			x = FlxG.mouse.screenX;
			y = FlxG.mouse.screenY;
			down = true;
			just = FlxG.mouse.justPressed;
		}
		#end
		if (just) {
			for (b in buttons)
				if (x >= b.s.x && x <= b.s.x + b.s.width && y >= b.s.y && y <= b.s.y + b.s.height) {
					b.cb();
					if (world != null)
						apply();
					return;
				}
			dragging = true;
		} else if (down && dragging) {
			// arrastar move o cenário junto com o dedo
			cx -= (x - lastX) / world.zoom;
			cy -= (y - lastY) / world.zoom;
			apply();
		}
		if (!down)
			dragging = false;
		lastX = x;
		lastY = y;
	}

	override function destroy():Void {
		if (world != null) {
			FlxG.cameras.remove(world);
			FlxG.cameras.remove(ui);
			world = null;
			ui = null;
		}
		super.destroy();
	}
}

package states.editors;

import backend.Paths;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.group.FlxGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import haxe.Json;
import objects.Character;
import ui.EditorTheme;
import ui.MiniUi;
#if sys
import sys.io.File;
#end

class StageEditorState extends FlxState {
	static var POINTS = ["gf", "dad", "bf"];

	var name:String = "default";
	var data:Dynamic;
	var sel:Int = 0;
	var pan:Bool = false;
	var dirty:Bool = false;
	var armed:Bool = false;
	var dragging:Bool = false;
	var lx:Float = 0;
	var ly:Float = 0;
	var world:FlxCamera;
	var scene:FlxGroup;
	var chars:Array<Character> = [];
	var sprites:Array<FlxSprite> = [];
	var ui:MiniUi;
	var info:FlxText;

	override function create():Void {
		super.create();
		EditorTheme.init();
		// camera do cenario embaixo, camera da interface por cima
		world = new FlxCamera();
		world.bgColor = 0xFF202028;
		var hud = new FlxCamera();
		hud.bgColor = FlxColor.TRANSPARENT;
		FlxG.cameras.reset(world);
		FlxG.cameras.add(hud, false);
		FlxG.cameras.setDefaultDrawTarget(world, false);
		FlxG.cameras.setDefaultDrawTarget(hud, true);
		FlxG.camera = hud;
		world.zoom = 0.5;
		scene = new FlxGroup();
		scene.cameras = [world];
		add(scene);

		info = new FlxText(10, 8, 1000, "", 18);
		info.font = Paths.font("vcr.ttf");
		add(info);

		ui = new MiniUi(this);
		ui.camera = hud;
		var row = 0;
		function btn(label:String, cb:Void->Void) {
			ui.add(1070, 10 + row * 46, 200, 40, label, cb);
			row++;
		}
		btn("Next item", function() select(1));
		btn("Previous item", function() select(-1));
		btn("Add image", function() imageForm(true));
		btn("Edit image", function() imageForm(false));
		btn("Delete image", removeImage);
		btn("Front / back", toggleFront);
		btn("Layer up", function() layer(1));
		btn("Layer down", function() layer(-1));
		btn("Open / zoom", stageForm);
		btn("Move / pan view", function() {
			pan = !pan;
			refresh();
		});
		btn("View +", function() world.zoom = Math.min(1.5, world.zoom + 0.1));
		btn("View -", function() world.zoom = Math.max(0.2, world.zoom - 0.1));
		btn("Save", save);
		btn("Back", leave);
		load(name);
	}

	function load(id:String):Void {
		name = id;
		var d:Dynamic = Paths.json('data/stages/$id.json');
		if (d == null)
			d = {zoom: 0.9, objects: []};
		if (d.bf == null) d.bf = [770, 450];
		if (d.dad == null) d.dad = [120, 440];
		if (d.gf == null) d.gf = [370, 130];
		if (d.objects == null) d.objects = [];
		data = d;
		sel = 0;
		dirty = armed = false;
		rebuild();
	}

	function objects():Array<Dynamic>
		return data.objects;

	// itens: primeiro as imagens, depois gf, dad e bf
	function rebuild():Void {
		for (m in scene.members.copy())
			if (m != null)
				m.destroy();
		scene.clear();
		sprites = [];
		chars = [];
		var front:Array<FlxSprite> = [];
		for (o in objects()) {
			var img = Paths.image(o.image);
			var s = new FlxSprite(o.x, o.y);
			if (img != null)
				s.loadGraphic(img);
			var sc:Float = o.scale != null ? o.scale : 1;
			s.scale.set(sc, sc);
			s.updateHitbox();
			var sf:Float = o.scroll != null ? o.scroll : 1;
			s.scrollFactor.set(sf, sf);
			sprites.push(s);
			if (o.front == true)
				front.push(s);
			else
				scene.add(s);
		}
		for (p in POINTS) {
			var pt:Array<Float> = Reflect.field(data, p);
			var c = Character.create(pt[0], pt[1], p, p == "bf");
			chars.push(c);
			scene.add(c);
		}
		for (s in front)
			scene.add(s);
		refresh();
	}

	function refresh():Void {
		var n = objects().length;
		var what = sel >= n ? POINTS[sel - n] + " position" : Std.string(objects()[sel].image) + (objects()[sel].front == true ? " (front)" : "");
		for (i in 0...sprites.length)
			sprites[i].alpha = i == sel ? 0.75 : 1;
		info.text = 'Stage: $name${dirty ? " *" : ""}  zoom ${data.zoom}\nSelected: $what\nDrag: ${pan ? "pan view" : "move selected"}';
	}

	function changed():Void {
		dirty = true;
		armed = false;
		rebuild();
	}

	function select(d:Int):Void {
		var total = objects().length + POINTS.length;
		sel = (sel + d + total) % total;
		refresh();
	}

	function imageForm(isNew:Bool):Void {
		if (!isNew && sel >= objects().length) {
			info.text = "Select an image first.";
			return;
		}
		var o:Dynamic = isNew ? {image: 'stages/$name/', x: 0.0, y: 0.0, scale: 1.0, scroll: 1.0} : objects()[sel];
		openSubState(new FormSubState(["Image (inside images/, no .png)", "Scale", "Scroll factor (parallax)", "X", "Y"], [
			o.image, Std.string(o.scale != null ? o.scale : 1), Std.string(o.scroll != null ? o.scroll : 1), Std.string(o.x), Std.string(o.y)
		], function(v) {
			if (!Paths.exists('images/${v[0]}.png'))
				return 'Not found: images/${v[0]}.png';
			var nums = [for (i in 1...5) Std.parseFloat(v[i])];
			for (f in nums)
				if (Math.isNaN(f))
					return "Scale, scroll, X and Y must be numbers";
			o.image = v[0];
			o.scale = nums[0];
			o.scroll = nums[1];
			o.x = nums[2];
			o.y = nums[3];
			if (isNew) {
				objects().push(o);
				sel = objects().length - 1;
			}
			changed();
			return null;
		}));
	}

	function removeImage():Void {
		if (sel >= objects().length)
			return;
		objects().splice(sel, 1);
		sel = 0;
		changed();
	}

	function toggleFront():Void {
		if (sel >= objects().length)
			return;
		objects()[sel].front = objects()[sel].front != true;
		changed();
	}

	function layer(d:Int):Void {
		var to = sel + d;
		if (sel >= objects().length || to < 0 || to >= objects().length)
			return;
		var o = objects().splice(sel, 1)[0];
		objects().insert(to, o);
		sel = to;
		changed();
	}

	function stageForm():Void {
		openSubState(new FormSubState(["Stage name", "Game zoom"], [name, Std.string(data.zoom)], function(v) {
			var zoom = Std.parseFloat(v[1]);
			if (!~/^[A-Za-z0-9_-]+$/.match(v[0]) || Math.isNaN(zoom) || zoom <= 0)
				return "Use letters, numbers, - or _ and a zoom above 0";
			if (v[0] == name) {
				data.zoom = zoom;
				changed();
				return null;
			}
			if (dirty)
				return "Save the current stage first";
			var exists = Paths.exists('data/stages/${v[0]}.json');
			load(v[0]);
			if (!exists) {
				data.zoom = zoom;
				changed();
			}
			return null;
		}));
	}

	function save():Void {
		#if sys
		var mod = Paths.currentMod();
		if (mod == "" || !Paths.externalReady) {
			info.text = "Select a MOD before saving. The base game is not changed.";
			return;
		}
		try {
			var dir = Paths.modsDir() + mod + "/data/stages/";
			if (!Paths.ensureDir(dir))
				throw "could not create " + dir;
			File.saveContent(dir + name + ".json", Json.stringify(data, null, " "));
			dirty = armed = false;
			refresh();
		} catch (e:Dynamic) {
			info.text = "Save error: " + Std.string(e);
		}
		#end
	}

	function leave():Void {
		if (dirty && !armed) {
			armed = true;
			info.text = "Unsaved changes! Tap Back again to discard.";
			return;
		}
		TransitionSubState.go(new states.MainMenuState());
	}

	override function update(elapsed:Float):Void {
		super.update(elapsed);
		ui.update(elapsed);
		if (subState != null)
			return;
		if (ui.just && !ui.hitBtn && ui.px < 1060) {
			dragging = true;
			lx = ui.px;
			ly = ui.py;
		}
		if (dragging && !ui.down) {
			dragging = false;
			refresh();
		}
		if (dragging) {
			var dx = Math.round((ui.px - lx) / world.zoom);
			var dy = Math.round((ui.py - ly) / world.zoom);
			if (dx != 0 || dy != 0) {
				lx = ui.px;
				ly = ui.py;
				move(dx, dy);
			}
		}
		#if android
		if (FlxG.android.justReleased.BACK)
			leave();
		#end
		if (FlxG.keys.justPressed.ESCAPE)
			leave();
	}

	function move(dx:Float, dy:Float):Void {
		if (pan) {
			world.scroll.x -= dx;
			world.scroll.y -= dy;
			return;
		}
		dirty = true;
		armed = false;
		var n = objects().length;
		if (sel < n) {
			var o = objects()[sel];
			o.x += dx;
			o.y += dy;
			sprites[sel].setPosition(o.x, o.y);
		} else {
			var pt:Array<Float> = Reflect.field(data, POINTS[sel - n]);
			pt[0] += dx;
			pt[1] += dy;
			chars[sel - n].x += dx;
			chars[sel - n].y += dy;
		}
	}

	override function destroy():Void {
		EditorTheme.release();
		super.destroy();
	}
}

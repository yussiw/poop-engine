package scripting;

#if LUA_ALLOWED

import backend.Lang;
import backend.Options;
import objects.Character;
import objects.Note;
import flixel.FlxG;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxTimer;
import hxluajit.Lua;
import hxluajit.LuaL;
import hxluajit.Types;

// Script .lua. Estende Script para entrar na mesma lista (e nos mesmos eventos) dos .hx.
// Os helpers do .hx (criados em interp.variables) sao reaproveitados aqui.
@:unreflective
class LuaScript extends Script {
	static var current:LuaScript;

	var vm:cpp.RawPointer<Lua_State>;
	var funcs:Array<Array<Dynamic>->Dynamic> = [];
	var objs:Map<String, Dynamic> = new Map();

	public function new(code:String, name:String, owner:Dynamic) {
		super("", name, owner);
		vm = LuaL.newstate();
		LuaL.openlibs(vm);
		bind();
		var prev = current;
		current = this;
		if (LuaL.loadbuffer(vm, code, haxe.io.Bytes.ofString(code).length, "@" + name) != 0 || Lua.pcall(vm, 0, 0, 0) != 0) {
			luaError();
			ok = false;
		}
		current = prev;
	}

	function luaError():Void {
		var msg:String = (Lua.tostring(vm, -1) : String);
		Lua.pop(vm, 1);
		fail(msg);
	}

	override public function call(fn:String, ?args:Array<Dynamic>):Dynamic {
		if (!ok || disabled || vm == null)
			return null;
		Lua.getfield(vm, Lua.GLOBALSINDEX, fn);
		if (Lua.type(vm, -1) != Lua.TFUNCTION) {
			Lua.pop(vm, 1);
			return null;
		}
		var n = 0;
		if (args != null)
			for (a in args) {
				push(a);
				n++;
			}
		var prev = current;
		current = this;
		var result:Dynamic = null;
		if (Lua.pcall(vm, n, 1, 0) != 0)
			luaError();
		else {
			result = read(vm, -1);
			Lua.pop(vm, 1);
		}
		current = prev;
		return result;
	}

	public function close():Void {
		if (vm != null)
			Lua.close(vm);
		vm = null;
		ok = false;
	}

	function push(v:Dynamic):Void {
		if (v == null)
			Lua.pushnil(vm);
		else if (Std.isOfType(v, Bool))
			Lua.pushboolean(vm, (v : Bool) ? 1 : 0);
		else if (Std.isOfType(v, Float))
			Lua.pushnumber(vm, (v : Float));
		else if (Std.isOfType(v, String))
			Lua.pushstring(vm, (v : String));
		else if (Std.isOfType(v, Note)) {
			var note:Note = v;
			Lua.createtable(vm, 0, 4);
			field("lane", note.lane);
			field("strumTime", note.strumTime);
			field("mustPress", note.mustPress);
			field("sustainLength", note.sustainLength);
		} else
			Lua.pushnil(vm);
	}

	function field(k:String, v:Dynamic):Void {
		push(v);
		Lua.setfield(vm, -2, k);
	}

	static function read(L:cpp.RawPointer<Lua_State>, i:Int):Dynamic {
		var t = Lua.type(L, i);
		if (t == Lua.TBOOLEAN)
			return Lua.toboolean(L, i) != 0;
		if (t == Lua.TNUMBER)
			return (Lua.tonumber(L, i) : Float);
		if (t == Lua.TSTRING)
			return (Lua.tostring(L, i) : String);
		return null;
	}

	// Unica funcao C: o upvalue diz qual funcao Haxe chamar.
	static function dispatch(L:cpp.RawPointer<Lua_State>):Int {
		var s = current;
		if (s == null)
			return 0;
		var id:Int = Lua.tointeger(L, Lua.upvalueindex(1));
		var args:Array<Dynamic> = [for (i in 0...Lua.gettop(L)) read(L, i + 1)];
		try {
			var r = s.funcs[id](args);
			if (r == null)
				return 0;
			s.push(r);
			return 1;
		} catch (e:Dynamic) {
			s.fail(Std.string(e));
			return 0;
		}
	}

	function def(name:String, f:Array<Dynamic>->Dynamic):Void {
		Lua.pushinteger(vm, funcs.length);
		funcs.push(f);
		Lua.pushcclosure(vm, cpp.Function.fromStaticFunction(dispatch), 1);
		Lua.setfield(vm, Lua.GLOBALSINDEX, name);
	}

	function helper(name:String, args:Array<Dynamic>):Dynamic
		return Reflect.callMethod(null, interp.variables.get(name), args);

	// "bf", "camHUD", "FlxG.camera" ou o nome de um sprite criado pelo script.
	function find(path:String):Dynamic {
		var parts = path.split(".");
		var first = parts.shift();
		var o:Dynamic = objs.get(first);
		if (o == null && owner != null)
			o = Reflect.getProperty(owner, first);
		if (o == null)
			o = Script.getGlobals().get(first);
		for (p in parts) {
			if (o == null)
				break;
			o = Std.isOfType(o, Array) ? (o : Array<Dynamic>)[Std.parseInt(p)] : Reflect.getProperty(o, p);
		}
		if (o == null)
			throw 'object not found: $path';
		return o;
	}

	function property(path:String):{obj:Dynamic, name:String} {
		var i = path.lastIndexOf(".");
		if (i < 0)
			return {obj: owner, name: path};
		return {obj: find(path.substr(0, i)), name: path.substr(i + 1)};
	}

	function bind():Void {
		def("print", function(a) {
			trace('[script $name] ' + a.join(" "));
			return null;
		});
		def("getProperty", function(a) {
			var p = property(a[0]);
			return Reflect.getProperty(p.obj, p.name);
		});
		def("setProperty", function(a) {
			var p = property(a[0]);
			Reflect.setProperty(p.obj, p.name, a[1]);
			return null;
		});
		def("createSprite", function(a) {
			objs.set(a[0], helper("createSprite", [a[1], a[2], a[3]]));
			return null;
		});
		def("createText", function(a) {
			objs.set(a[0], helper("createText", [a[1], a[2], a[3], a[4], a[5] == null ? 16 : a[5]]));
			return null;
		});
		def("add", function(a) {
			helper("add", [find(a[0])]);
			return null;
		});
		def("addHUD", function(a) {
			helper("addHUD", [find(a[0])]);
			return null;
		});
		def("remove", function(a) {
			helper("remove", [find(a[0])]);
			return null;
		});
		def("tween", function(a) {
			var target = property(a[0]);
			var values:Dynamic = {};
			Reflect.setField(values, target.name, a[1]);
			var done:String = a[4];
			FlxTween.tween(target.obj, values, a[2], {
				ease: a[3] == null ? FlxEase.linear : Reflect.field(FlxEase, a[3]),
				onComplete: function(_) {
					if (done != null)
						call(done);
				}
			});
			return null;
		});
		def("timer", function(a) {
			var fn:String = a[1];
			new FlxTimer().start(a[0], function(_) call(fn), a[2] == null ? 1 : Std.int(a[2]));
			return null;
		});
		def("playSound", function(a) {
			helper("playSound", [a[0], a[1] == null ? 1 : a[1]]);
			return null;
		});
		def("playVideo", function(a) {
			helper("playVideo", [a[0]]);
			return null;
		});
		def("setNoteSkin", function(a) {
			helper("setNoteSkin", [a[0], a[1]]);
			return null;
		});
		def("playAnim", function(a) {
			var o:Dynamic = find(a[0]);
			if (Std.isOfType(o, Character))
				(o : Character).playAnim(a[1]);
			else
				(o : flixel.FlxSprite).animation.play(a[1], true);
			return null;
		});
		def("cameraShake", function(a) {
			FlxG.camera.shake(a[0], a[1]);
			return null;
		});
		def("setVar", function(a) {
			Script.shared.set(a[0], a[1]);
			return null;
		});
		def("getVar", function(a) return Script.shared.get(a[0]));
		def("option", function(a) return Options.get(a[0]));
		def("translate", function(a) return Lang.get(a[0]));
		def("cancelEvent", function(a) {
			Script.cancelled = true;
			return null;
		});
	}
}
#end

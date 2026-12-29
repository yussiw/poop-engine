package backend;

import scripting.Script;

import openfl.Lib;
import openfl.display.Sprite;
import openfl.text.TextField;
import openfl.text.TextFormat;
import openfl.events.UncaughtErrorEvent;
#if sys
import sys.io.File;
import sys.FileSystem;
#end

class CrashHandler {
	static var initialized:Bool = false;
	static var showing:Bool = false;
	static var recording:Bool = false;
	static var seen:Map<String, String> = new Map();
	static var notice:TextField;
	static var noticeId:Int = 0;
	static var written:Int = 0;

	public static function init():Void {
		if (initialized)
			return;
		initialized = true;

		try {
			Lib.current.loaderInfo.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, onUncaught);
		} catch (e:Dynamic) {
			trace("[CrashHandler] Nao foi possivel registrar o listener: " + Std.string(e));
		}

		#if cpp
		try {
			untyped __global__.__hxcpp_set_critical_error_handler(onCritical);
		} catch (e:Dynamic) {
			trace("[CrashHandler] Nao foi possivel registrar o handler nativo: " + Std.string(e));
		}
		#end
	}

	public static function record(kind:String, error:Dynamic, ?script:String, ?stack:Array<haxe.CallStack.StackItem>, fatal:Bool = true):String {
		if (recording)
			return "";
		recording = true;
		var path = "";
		try {
			path = write(kind, error, script, stack, fatal);
		} catch (e:Dynamic) {
			trace("[CrashHandler] Falha ao registrar: " + Std.string(e));
		}
		recording = false;
		return path;
	}

	static function write(kind:String, error:Dynamic, script:String, stack:Array<haxe.CallStack.StackItem>, fatal:Bool):String {
		var message = Std.string(error);
		var key = kind + "|" + script + "|" + message;
		// O mesmo erro (inclusive fatal) se repete a cada frame: grava so uma vez.
		if (seen.exists(key))
			return seen.get(key);
		// Teto de relatorios por sessao: evita centenas de crash-log*.txt.
		if (written >= 10)
			return "";
		written++;
		var line = findLine(error);
		var explanation = explain(message);
		var report = "POOP ENGINE - CRASH REPORT\n";
		report += "Data: " + Date.now().toString() + "\n";
		report += "Tipo: " + kind + "\n";
		report += "Versao: 0.1.0\n";
		report += "Plataforma: " + platform() + "\n";
		report += "Script: " + (script == null || script == "" ? Lang.get("crash.noScript", "Unknown") : script) + "\n";
		report += Lang.get("crash.line", "Line: ") + (line == "" ? Lang.get("crash.noLine", "Unknown; check the stack trace") : line) + "\n";
		report += "\nERRO:\n" + message + "\n";
		report += "\nEXPLICACAO:\n" + explanation + "\n";
		report += "\nSTACK TRACE:\n";
		report += stack == null || stack.length == 0 ? "Stack trace indisponivel.\n" : haxe.CallStack.toString(stack);
		report += "\n\n";

		#if sys
		var path = saveReport(report);
		#else
		var path = "";
		#end
		seen.set(key, path);
		if (path != "")
			trace("[CrashHandler] Relatorio salvo em: " + path);
		else
			trace("[CrashHandler] Nao foi possivel salvar o relatorio.");

		if (fatal)
			showError(report, path);
		else
			showNotice((script == null ? kind : script) + ": " + message);
		return path;
	}

	static function onUncaught(event:UncaughtErrorEvent):Void {
		try {
			event.preventDefault();
		} catch (e:Dynamic) {}
		record("ERRO NAO TRATADO", event.error, null, haxe.CallStack.exceptionStack(), true);
	}

	#if cpp
	static function onCritical(message:String):Void {
		record("ERRO NATIVO CRITICO", message, null, haxe.CallStack.callStack(), false);
		Sys.exit(1);
	}
	#end

	#if sys
	static function makeDirectories(dir:String):Bool {
		try {
			if (FileSystem.exists(dir))
				return FileSystem.isDirectory(dir);
			var parent = haxe.io.Path.directory(haxe.io.Path.removeTrailingSlashes(dir));
			if (parent != "" && parent != dir && !FileSystem.exists(parent))
				makeDirectories(haxe.io.Path.addTrailingSlash(parent));
			FileSystem.createDirectory(dir);
			return FileSystem.exists(dir) && FileSystem.isDirectory(dir);
		} catch (e:Dynamic) {
			return false;
		}
	}

	static function saveReport(report:String):String {
		var dirs:Array<String> = [];
		#if android
		dirs.push("/storage/emulated/0/.PoopEngine/crashs/");
		dirs.push("/sdcard/.PoopEngine/crashs/");
		#end
		try {
			var mods = Paths.modsDir();
			if (mods != null && mods != "" && mods != "mods/") {
				var root = haxe.io.Path.directory(haxe.io.Path.removeTrailingSlashes(mods));
				dirs.push(haxe.io.Path.addTrailingSlash(root) + "crashs/");
			}
		} catch (e:Dynamic) {}
		#if android
		// Pasta do proprio app: nao precisa de permissao, mesmo antes do Paths.init.
		dirs.push("/storage/emulated/0/Android/data/com.poopengine.game/files/crashs/");
		try {
			dirs.push(haxe.io.Path.addTrailingSlash(lime.system.System.applicationStorageDirectory) + "crashs/");
		} catch (e:Dynamic) {}
		#end
		#if !android
		try {
			dirs.push(haxe.io.Path.addTrailingSlash(Sys.getCwd()) + ".PoopEngine/crashs/");
		} catch (e:Dynamic) {}
		#end

		for (dir in dirs) {
			try {
				if (!makeDirectories(dir))
					continue;
				var index = 0;
				var path = "";
				do {
					path = dir + "crash-log" + index + ".txt";
					index++;
				} while (FileSystem.exists(path));
				File.saveContent(path, report);
				return path;
			} catch (e:Dynamic) {
				trace("[CrashHandler] Falhou em " + dir + ": " + Std.string(e));
			}
		}
		return "";
	}
	#end

	static function findLine(error:Dynamic):String {
		try {
			var value = Reflect.field(error, "line");
			if (value != null)
				return Std.string(value);
		} catch (e:Dynamic) {}
		try {
			var value = Reflect.field(error, "pos");
			if (value != null)
				return Std.string(value);
		} catch (e:Dynamic) {}
		var text = Std.string(error);
		var pattern = ~/line\s+(\d+)/i;
		if (pattern.match(text))
			return pattern.matched(1);
		return "";
	}

	static function explain(message:String):String {
		var m = message.toLowerCase();
		if (m.indexOf("null") >= 0)
			return Lang.get("crash.null", "The game used a null value. Check that the object was created before using it.");
		if (m.indexOf("out of bounds") >= 0 || m.indexOf("outside bounds") >= 0 || m.indexOf("index") >= 0)
			return "O codigo tentou acessar uma posicao inexistente de um array ou lista. Confira os indices e o tamanho da colecao.";
		if (m.indexOf("not found") >= 0 || m.indexOf("does not exist") >= 0)
			return Lang.get("crash.missing", "Something was not found. Check the path and whether it is included in the project.");
		if (m.indexOf("type") >= 0 || m.indexOf("cast") >= 0)
			return "Pode ter ocorrido uma incompatibilidade de tipos: o codigo recebeu um valor diferente do esperado.";
		return Lang.get("crash.unknown", "Exact cause unknown. Use the error message and stack trace above.");
	}

	static function platform():String {
		#if android
		return "Android";
		#elseif windows
		return "Windows";
		#elseif linux
		return "Linux";
		#elseif mac
		return "macOS";
		#elseif html5
		return "HTML5";
		#else
		return "Desconhecida";
		#end
	}

	// Aviso pequeno que some sozinho: erro de script nao derruba o jogo.
	static function showNotice(message:String):Void {
		try {
			if (Lib.current == null || Lib.current.stage == null)
				return;
			if (notice == null) {
				notice = new TextField();
				notice.defaultTextFormat = new TextFormat("_typewriter", 16, 0xFFFFFF);
				notice.background = true;
				notice.backgroundColor = 0x8B0000;
				notice.selectable = false;
				notice.mouseEnabled = false;
				notice.wordWrap = true;
				notice.multiline = true;
				notice.x = 8;
				notice.y = 30;
				notice.height = 64;
			}
			notice.width = Math.max(100, Lib.current.stage.stageWidth - 16);
			notice.text = message;
			Lib.current.addChild(notice);
			var id = ++noticeId;
			haxe.Timer.delay(function() {
				if (id == noticeId && notice.parent != null)
					notice.parent.removeChild(notice);
			}, 5000);
		} catch (e:Dynamic) {}
	}

	// Para o jogo, senao ele continua rodando (e errando) atras da tela.
	static function freezeGame():Void {
		try {
			if (flixel.FlxG.game == null)
				return;
			@:privateAccess flixel.FlxG.game.removeEventListener(openfl.events.Event.ENTER_FRAME, flixel.FlxG.game.onEnterFrame);
			flixel.FlxG.sound.pause();
		} catch (e:Dynamic) {}
	}

	static function showError(report:String, path:String):Void {
		if (showing)
			return;
		showing = true;
		freezeGame();
		try {
			var root = Lib.current;
			if (root == null)
				return;
			var width = root.stage != null && root.stage.stageWidth > 0 ? root.stage.stageWidth : 1280;
			var height = root.stage != null && root.stage.stageHeight > 0 ? root.stage.stageHeight : 720;

			var overlay = new Sprite();
			overlay.graphics.beginFill(0x08090D, 0.97);
			overlay.graphics.drawRect(0, 0, width, height);
			overlay.graphics.endFill();

			var text = new TextField();
			text.x = 24;
			text.y = 24;
			text.width = Math.max(100, width - 48);
			text.height = Math.max(100, height - 120);
			text.multiline = true;
			text.wordWrap = true;
			text.selectable = true;
			text.defaultTextFormat = new TextFormat("_typewriter", Std.int(Math.max(12, Math.min(18, width / 65))), 0xF2F2F2);
			text.text = "POOP ENGINE - FATAL ERROR\n\n" + Lang.get("crash.intro", "The game crashed and cannot continue.") + "\n" + Lang.get("crash.report", "Report: ") + (path == "" ? Lang.get("crash.noSave", "could not be saved") : path) + "\n\n" + report;
			overlay.addChild(text);

			#if sys
			var close = new TextField();
			close.defaultTextFormat = new TextFormat("_typewriter", 28, 0xFFFFFF);
			close.background = true;
			close.backgroundColor = 0x8B0000;
			close.selectable = false;
			close.text = Lang.get("crash.close", " CLOSE GAME ");
			close.width = 240;
			close.height = 48;
			close.x = width - 264;
			close.y = height - 72;
			close.addEventListener(openfl.events.MouseEvent.CLICK, function(_) Sys.exit(1));
			overlay.addChild(close);
			#end
			root.addChild(overlay);
		} catch (e:Dynamic) {
			trace("[CrashHandler] Falha ao mostrar a tela de erro: " + Std.string(e));
		}
	}
}

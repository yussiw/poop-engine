package;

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
	static var lastReportPath:String = "";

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
		var message = Std.string(error);
		var line = findLine(error);
		var explanation = explain(message);
		var report = "POOP ENGINE - CRASH REPORT\n";
		report += "Data: " + Date.now().toString() + "\n";
		report += "Tipo: " + kind + "\n";
		report += "Versao: 0.1.0\n";
		report += "Plataforma: " + platform() + "\n";
		report += "Script: " + (script == null || script == "" ? "Nao identificado" : script) + "\n";
		report += "Linha: " + (line == "" ? "Nao identificada no objeto do erro; consulte o stack trace" : line) + "\n";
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
		lastReportPath = path;
		if (path != "")
			trace("[CrashHandler] Relatorio salvo em: " + path);
		else
			trace("[CrashHandler] Nao foi possivel salvar o relatorio.");

		if (fatal)
			showError(report, path);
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
			} catch (e:Dynamic) {}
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
			return "O jogo tentou acessar uma propriedade ou chamar uma funcao usando um valor nulo. Verifique se o objeto foi criado e inicializado antes do uso.";
		if (m.indexOf("out of bounds") >= 0 || m.indexOf("outside bounds") >= 0 || m.indexOf("index") >= 0)
			return "O codigo tentou acessar uma posicao inexistente de um array ou lista. Confira os indices e o tamanho da colecao.";
		if (m.indexOf("not found") >= 0 || m.indexOf("does not exist") >= 0)
			return "Um arquivo, recurso, classe ou identificador nao foi encontrado. Confira o caminho e se o recurso esta incluido no projeto.";
		if (m.indexOf("type") >= 0 || m.indexOf("cast") >= 0)
			return "Pode ter ocorrido uma incompatibilidade de tipos: o codigo recebeu um valor diferente do esperado.";
		return "Nao foi possivel determinar automaticamente a causa exata. Use a mensagem original e o stack trace acima para localizar a origem.";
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

	static function showError(report:String, path:String):Void {
		if (showing)
			return;
		showing = true;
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
			text.height = Math.max(100, height - 48);
			text.multiline = true;
			text.wordWrap = true;
			text.selectable = true;
			text.defaultTextFormat = new TextFormat("_typewriter", Std.int(Math.max(12, Math.min(18, width / 65))), 0xF2F2F2);
			text.text = "POOP ENGINE - FATAL ERROR\n\nO jogo encontrou um erro e nao pode continuar normalmente.\nRelatorio: " + (path == "" ? "nao foi possivel salvar" : path) + "\n\n" + report;
			overlay.addChild(text);
			root.addChild(overlay);
		} catch (e:Dynamic) {
			trace("[CrashHandler] Falha ao mostrar a tela de erro: " + Std.string(e));
		}
	}
}

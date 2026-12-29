package backend;

import backend.Options;
import animate.FlxAnimateAssets;
import animate.FlxAnimateFrames;
import objects.Alphabet;
import objects.Character;
import scripting.ScriptedCharacter;
import scripting.ScriptedFlxSprite;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import haxe.Json;
import openfl.Assets;
import openfl.display.BitmapData;
import openfl.media.Sound;
import polymod.Polymod;
import polymod.PolymodConfig;
import polymod.backends.PolymodAssets.PolymodAssetType;
#if sys
import sys.FileSystem;
import sys.io.File;
#end

@:keep
class Paths {
	static var rootPath:String = null;
	static var activeMod:String = "";
	static var addons:Array<String> = [];
	static var frameCache:Map<String, FlxAtlasFrames> = new Map();

	static var soundCache:Map<String, Sound> = new Map();
	static var animCache:Map<String, Array<Int>> = new Map();
	static var infoCache:Map<String, ModInfo> = new Map();

	static var assetList:Array<String> = null;
	static var loadedImages:Map<String, Bool> = new Map();

	public static var externalReady:Bool = false;
	static var asked:Bool = false;
	static var purgePending:Bool = false;
	static var switchHooked:Bool = false;
	static var diag:String = "";

	public static function diagnostics():String
		return diag;
	public static function requestAgain():Void {
		#if android
		asked = false;
		requestStorage();
		#end
	}
	#if android
	static function androidInfo():Void {
		try {
			diag += "sdk=" + extension.androidtools.os.Build.VERSION.SDK_INT + " todosArquivos=" + extension.androidtools.os.Environment.isExternalStorageManager() + "\n";
		} catch (e:Dynamic) {
			diag += "androidtools error: " + Std.string(e).substr(0, 60) + "\n";
		}
	}
	#end
	#if android
	static function requestStorage():Void {
		if (asked)
			return;
		asked = true;
		try {
			if (extension.androidtools.os.Build.VERSION.SDK_INT >= 33)
				extension.androidtools.Permissions.requestPermissions(['READ_MEDIA_IMAGES', 'READ_MEDIA_VIDEO', 'READ_MEDIA_AUDIO']);
			else
				extension.androidtools.Permissions.requestPermissions(['READ_EXTERNAL_STORAGE', 'WRITE_EXTERNAL_STORAGE']);
			if (extension.androidtools.os.Build.VERSION.SDK_INT >= 30 && !extension.androidtools.os.Environment.isExternalStorageManager())
				extension.androidtools.Settings.requestSetting('MANAGE_APP_ALL_FILES_ACCESS_PERMISSION');
		} catch (e:Dynamic) {
			trace('[Paths] falha ao pedir permissao: $e');
		}
	}
	#end
	public static function retryExternal():Bool {
		if (externalReady)
			return false;
		init();
		return externalReady;
	}

	public static function init():Void {
		#if sys
		diag = "";
		#if android
		requestStorage();
		androidInfo();
		#end
		rootPath = findWritableRoot();
		#if android
		externalReady = rootPath != null && rootPath.indexOf(".PoopEngine") >= 0;
		#else
		externalReady = true;
		#end
		mkdirs(modsDir());
		mkdirs(addonsDir());
		addons = listAddons();
		infoCache.clear();
		var saved:String = FlxG.save.data.mod;
		activeMod = (saved != null && saved != "" && FileSystem.exists(modsDir() + saved) && FileSystem.isDirectory(modsDir() + saved)) ? saved : "";
		initScriptClasses();
		trace('[Paths] raiz=$rootPath mods=${modsDir()} ativo="$activeMod" encontrados=${listMods()} addons=$addons');
		#end
	}

	#if sys
	static function mkdirs(dir:String):Bool {
		try {
			if (FileSystem.exists(dir))
				return FileSystem.isDirectory(dir);
			var parent = haxe.io.Path.directory(haxe.io.Path.removeTrailingSlashes(dir));
			if (parent != "" && !FileSystem.exists(parent))
				mkdirs(parent);
			FileSystem.createDirectory(dir);
			return FileSystem.exists(dir);
		} catch (e:Dynamic) {
			diag += "mkdir error: " + Std.string(e).substr(0, 60) + "\n";
			trace('[Paths] could not create $dir: $e');
			return false;
		}
	}

	static function probe(dir:String):Bool {
		var made = mkdirs(dir);
		var readable = false;
		var writable = false;
		var err = "";
		try {
			FileSystem.readDirectory(dir);
			readable = true;
		} catch (e:Dynamic) {
			err += " rd:" + Std.string(e).substr(0, 30);
		}
		try {
			File.saveContent(dir + ".probe", "ok");
			FileSystem.deleteFile(dir + ".probe");
			writable = true;
		} catch (e:Dynamic) {
			err += " wr:" + Std.string(e).substr(0, 30);
		}
		diag += dir + "\n  criou=" + made + " le=" + readable + " escreve=" + writable + err + "\n";
		return made && readable;
	}

	static function findWritableRoot():String {
		var candidates:Array<String> = [];
		#if android
		candidates.push("/storage/emulated/0/.PoopEngine/");
		candidates.push("/sdcard/.PoopEngine/");
		candidates.push(haxe.io.Path.addTrailingSlash(lime.system.System.applicationStorageDirectory));
		#else
		candidates.push(haxe.io.Path.addTrailingSlash(haxe.io.Path.directory(Sys.programPath())));
		candidates.push(haxe.io.Path.addTrailingSlash(lime.system.System.applicationStorageDirectory));
		#end
		for (c in candidates)
			if (probe(c))
				return c;
		return candidates[candidates.length - 1];
	}
	#end

	public static function ensureDir(dir:String):Bool {
		#if sys
		return mkdirs(dir);
		#else
		return false;
		#end
	}

	public static function modsDir():String {
		#if sys
		return (rootPath == null ? "" : rootPath) + "mods/";
		#else
		return "";
		#end
	}

	/** Pasta dos add-ons: mesma estrutura de um mod, mas todos ficam sempre ativos. */
	public static function addonsDir():String {
		#if sys
		return (rootPath == null ? "" : rootPath) + "addons/";
		#else
		return "";
		#end
	}

	public static function listMods():Array<String>
		return listFolders(modsDir());

	public static function listAddons():Array<String>
		return listFolders(addonsDir());

	static function listFolders(root:String):Array<String> {
		var out:Array<String> = [];
		#if sys
		try {
			for (n in FileSystem.readDirectory(root))
				if (!StringTools.startsWith(n, ".") && FileSystem.isDirectory(root + n))
					out.push(n);
		} catch (e:Dynamic) {}
		out.sort(function(a, b) return a.toLowerCase() < b.toLowerCase() ? -1 : 1);
		#end
		return out;
	}
	public static function modInfo(name:String):ModInfo {
		if (name == null || name == "")
			return null;
		var i = infoCache.get(name);
		if (i == null) {
			i = ModInfo.read(name, modsDir() + name + "/");
			infoCache.set(name, i);
		}
		return i;
	}

	public static function listModInfos():Array<ModInfo>
		return [for (n in listMods()) modInfo(n)];

	public static function modTitle(name:String):String {
		if (name == null || name == "")
			return "base";
		var i = modInfo(name);
		return i == null ? name : i.name;
	}

	public static function currentMod():String
		return activeMod;
	public static function setMod(name:String):Void {
		activeMod = name == null ? "" : name;
		FlxG.save.data.mod = activeMod;
		FlxG.save.flush();
		initScriptClasses();
		clearCache();
	}
	public static function nextMod():String {
		var all = [""].concat(listMods());
		var i = all.indexOf(activeMod);
		setMod(all[(i + 1) % all.length]);
		return activeMod;
	}
	public static function reload():Void {
		init();
		clearCache();
	}

	/**
	 * Loads .hxc scripted classes using the Polymod/HScript class system.
	 * The legacy .hx event-script loader remains separate and unchanged.
	 */
	static function initScriptClasses():Void {
		#if sys
		PolymodConfig.scriptClassExt = [".hxc"];
		Polymod.clearScripts();

		if (activeMod == "")
			return;

		var info = modInfo(activeMod);
		if (info == null || !info.hasMeta) {
			trace('[Paths] .hxc ignorado: o mod "$activeMod" precisa de _polymod_meta.json.');
			return;
		}

		try {
			Polymod.onError = function(error) trace('[Polymod] $error');
			Polymod.addDefaultImport(Character, "Character");
			Polymod.addImportAlias("Character", Character);
			Polymod.addDefaultImport(Paths, "Paths");
			Polymod.addImportAlias("Paths", Paths);
			Polymod.addDefaultImport(FlxG);
			Polymod.addDefaultImport(FlxSprite);
			Polymod.addDefaultImport(ScriptedFlxSprite, "ScriptedFlxSprite");
			Polymod.addImportAlias("ScriptedFlxSprite", ScriptedFlxSprite);

			var loaded = Polymod.init({
				modRoot: modsDir(),
				dirs: [activeMod],
				framework: OPENFL,
				assetPrefix: "",
				extensionMap: ["hxc" => PolymodAssetType.TEXT],
				apiVersionRule: ">=0.0.0",
				skipDependencyChecks: true,
				useScriptedClasses: true
			});

			var count = ScriptedCharacter.listScriptClasses().length;
			var spriteCount = ScriptedFlxSprite.listScriptClasses().length;
			trace('[Paths] Polymod .hxc: ${loaded == null ? 0 : loaded.length} mod(s), $count classe(s) de personagem, $spriteCount classe(s) de sprite.');
		} catch (e:Dynamic) {
			Polymod.clearScripts();
			trace('[Paths] erro ao carregar .hxc: $e');
		}
		#end
	}

	public static function clearCache():Void {
		purgePending = true;
		hookSwitch();
	}

	static function hookSwitch():Void {
		if (switchHooked)
			return;
		switchHooked = true;
		FlxG.signals.preStateSwitch.add(flush);
	}

	public static function flush():Void {
		if (!purgePending)
			return;
		purgePending = false;
		frameCache.clear();
		soundCache.clear();
		animCache.clear();
		Shaders.clear();
		Alphabet.resetCache();
		for (k in loadedImages.keys()) {
			var g = FlxG.bitmap.get(k);
			if (g != null) {
				g.persist = false;
				g.destroyOnNoUse = true;
			}
			FlxG.bitmap.removeByKey(k);
		}
		loadedImages.clear();
		FlxG.bitmap.clearCache();
		if (Lang.loaded)
			Lang.load(Lang.current);
	}

	static function fileIn(dir:String, key:String):String {
		#if sys
		var p = dir + "/" + key;
		if (FileSystem.exists(p) && !FileSystem.isDirectory(p))
			return p;
		#end
		return null;
	}

	// prioridade: mod ativo > add-ons (ordem alfabetica) > assets base
	static function modPath(key:String):String {
		#if sys
		if (activeMod != "") {
			var p = fileIn(modsDir() + activeMod, key);
			if (p != null)
				return p;
		}
		for (a in addons) {
			var p = fileIn(addonsDir() + a, key);
			if (p != null)
				return p;
		}
		#end
		return null;
	}

	/**
	 * Todas as versoes de um script: a do mod ativo (ou a base) e a de cada add-on.
	 * Scripts se somam, em vez de um substituir o outro.
	 */
	public static function scriptSources(key:String, addonsOnly:Bool = false):Array<{name:String, code:String}> {
		var out:Array<{name:String, code:String}> = [];
		#if sys
		if (!addonsOnly) {
			var m = activeMod == "" ? null : fileIn(modsDir() + activeMod, key);
			var t:String = null;
			if (m != null)
				t = File.getContent(m);
			else if (Assets.exists(asset(key)))
				t = Assets.getText(asset(key));
			if (t != null)
				out.push({name: key, code: stripBom(t)});
		}
		for (a in addons) {
			var p = fileIn(addonsDir() + a, key);
			if (p != null)
				out.push({name: 'addons/$a/$key', code: stripBom(File.getContent(p))});
		}
		#end
		return out;
	}

	/** Video em videos/<nome>.mp4: caminho (mod) ou bytes (dentro do app). */
	public static function video(name:String):Dynamic {
		var key = 'videos/$name.mp4';
		var m = modPath(key);
		if (m != null)
			return m;
		return Assets.exists(asset(key)) ? Assets.getBytes(asset(key)) : null;
	}

	static inline function asset(key:String):String
		return "assets/" + key;

	public static function list(dir:String, ext:String):Array<String> {
		var out:Array<String> = [];
		var prefix = StringTools.endsWith(dir, "/") ? dir : dir + "/";
		var suffix = "." + ext;
		#if sys
		var dirs = [for (a in addons) addonsDir() + a + "/" + prefix];
		if (activeMod != "")
			dirs.unshift(modsDir() + activeMod + "/" + prefix);
		for (d in dirs) {
			try {
				if (FileSystem.exists(d) && FileSystem.isDirectory(d))
					for (n in FileSystem.readDirectory(d))
						if (StringTools.endsWith(n, suffix) && out.indexOf(prefix + n) < 0)
							out.push(prefix + n);
			} catch (e:Dynamic) {}
		}
		#end
		var base = "assets/" + prefix;
		if (assetList == null)
			assetList = Assets.list();
		for (a in assetList) {
			if (StringTools.startsWith(a, base) && StringTools.endsWith(a, suffix) && a.indexOf("/", base.length) < 0) {
				var k = a.substr(7);
				if (out.indexOf(k) < 0)
					out.push(k);
			}
		}
		out.sort(function(a, b) return a < b ? -1 : 1);
		return out;
	}
	public static function exists(key:String):Bool
		return modPath(key) != null || Assets.exists(asset(key));

	public static function getText(key:String):String {
		var t:String = null;
		#if sys
		var m = modPath(key);
		if (m != null)
			t = File.getContent(m);
		#end
		if (t == null && Assets.exists(asset(key)))
			t = Assets.getText(asset(key));
		if (t != null && t.length > 0 && t.charCodeAt(0) == 0xFEFF)
			t = t.substr(1);
		return t;
	}

	public static function json(key:String):Dynamic {
		var t = getText(key);
		if (t == null)
			return null;
		try {
			return Json.parse(t);
		} catch (e:Dynamic) {
			trace('JSON invalido em $key: $e');
			return null;
		}
	}

	public static function image(key:String):FlxGraphic {
		var id = "images/" + key + ".png";
		var g = FlxG.bitmap.get(id);
		if (g != null)
			return g;
		var bmd:BitmapData = null;
		#if sys
		var m = modPath(id);
		if (m != null)
			bmd = BitmapData.fromFile(m);
		#end
		if (bmd == null && Assets.exists(asset(id)))
			bmd = Assets.getBitmapData(asset(id));
		if (bmd == null) {
			trace('Image not found: $id');
			return null;
		}
		g = FlxG.bitmap.add(bmd, false, id);
		g.persist = true;
		g.destroyOnNoUse = false;
		loadedImages.set(id, true);
		// manda pra GPU e libera a copia na RAM
		var ctx = FlxG.stage.context3D;
		if (Options.gpuCache && ctx != null) {
			@:privateAccess bmd.getTexture(ctx);
			bmd.disposeImage();
		}
		return g;
	}

	// Frames em cache podem ter sido destruidos (ex.: ao fechar o editor): FlxFramesCollection.destroy()
	// zera "frames" e "parent". Reaproveitar um desses da "Null Object Reference" no set_frames.
	static function cachedFrames(key:String):FlxAtlasFrames {
		var c = frameCache.get(key);
		if (c == null)
			return null;
		if (c.frames == null || c.parent == null) {
			frameCache.remove(key);
			return null;
		}
		return c;
	}

	public static function sparrow(key:String):FlxAtlasFrames {
		var cached = cachedFrames(key);
		if (cached != null)
			return cached;
		var g = image(key);
		var xml = getText("images/" + key + ".xml");
		if (g == null || xml == null) {
			trace('Atlas not found: $key');
			return null;
		}
		var f = FlxAtlasFrames.fromSparrow(g, xml);
		frameCache.set(key, f);
		return f;
	}

	/**
	 * Carrega um Texture Atlas do Adobe Animate / BetterTextureAtlas (pasta com
	 * Animation.json + spritemap1.json/png ...) em assets/images/<key>/.
	 * Respeita mods, igual ao sparrow().
	 */
	public static function animate(key:String):FlxAnimateFrames {
		var ck = "animate|" + activeMod + "|" + key;
		var cached = cachedFrames(ck);
		if (cached != null)
			return cast cached;
		hookAnimateAssets();
		var base = "images/" + key;
		var anim = getText(base + "/Animation.json");
		if (anim == null) {
			trace('Animate atlas not found: $key');
			return null;
		}
		var maps:Array<SpritemapInput> = [];
		var i = 1;
		while (true) {
			var j = getText(base + "/spritemap" + i + ".json");
			if (j == null)
				break;
			var g = image(key + "/spritemap" + i);
			if (g == null)
				break;
			maps.push({source: g, json: stripBom(j)});
			i++;
		}
		if (maps.length == 0) {
			trace('Atlas Animate sem spritemap: $key');
			return null;
		}
		var f = FlxAnimateFrames.fromAnimate(stripBom(anim), maps, null, ck);
		if (f != null) {
			frameCache.set(ck, f);
			hookSwitch();
		}
		return f;
	}

	static function stripBom(t:String):String
		return StringTools.replace(t, String.fromCharCode(0xFEFF), "");

	static var animateHooked:Bool = false;

	// fromAnimate() testa se a string do Animation.json é um caminho; evita isso com texto gigante.
	static function hookAnimateAssets():Void {
		if (animateHooked)
			return;
		animateHooked = true;
		var old = FlxAnimateAssets.exists;
		FlxAnimateAssets.exists = function(p, t) return p.length > 260 ? false : old(p, t);
	}

	public static function addAnim(spr:flixel.FlxSprite, name:String, prefix:String, fps:Float = 24, loop:Bool = true):Bool {
		var key = (spr.frames != null && spr.frames.parent != null ? spr.frames.parent.key : "") + "|" + prefix;
		var idx = animCache.get(key);
		if (idx != null) {
			if (idx.length == 0)
				return false;
			spr.animation.add(name, idx, fps, loop);
			return true;
		}
		spr.animation.addByPrefix(name, prefix, fps, loop);
		var a = spr.animation.getByName(name);
		animCache.set(key, a == null ? [] : a.frames.copy());
		return a != null;
	}
	public static function audio(id:String):Sound {
		#if sys
		var m = modPath(id);
		if (m != null)
			return Sound.fromFile(m);
		#end
		return Assets.exists(asset(id)) ? Assets.getSound(asset(id)) : null;
	}

	// Efeitos curtos ficam na memoria: nao decodifica do disco a cada uso.
	public static function sfx(name:String):Sound {
		var key = activeMod + "|" + name;
		var s = soundCache.get(key);
		if (s == null) {
			s = audio("sounds/" + name + ".ogg");
			if (s != null) {
				soundCache.set(key, s);
				hookSwitch();
			}
		}
		return s;
	}
	public static inline function music(name:String):Sound
		return audio("music/" + name + ".ogg");

	public static inline function font(name:String):String
		return "assets/fonts/" + name;
}

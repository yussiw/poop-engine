package backend;

import haxe.io.Path;
import haxe.zip.Reader;
#if sys
import sys.FileSystem;
import sys.io.File;
#end

/** Cria um mod vazio ou importa um .zip pra pasta mods/. */
class ModMaker {
	static var FOLDERS = [
		"data/characters", "data/stages", "data/weeks", "data/lang", "data/states", "data/config",
		"data/storymenu/menucharacters", "songs", "images/characters", "images/stages", "images/icons",
		"images/storymenu/menucharacters", "images/menus", "images/game", "music", "sounds", "shaders",
		"scripts/global", "stages"
	];

	static var README = 'POOP ENGINE - MOD FOLDER

_polymod_meta.json  Mod title, author and description. Required for .hxc classes.
data/songlist.json  Songs shown in Freeplay, e.g. ["my-song"]. It replaces the base list.
data/characters/    One <name>.json per character. Art goes in images/characters/.
data/stages/        One <name>.json per stage: zoom, bf, dad, gf, objects. Art goes in images/stages/.
data/weeks/         Story Mode: name, storyName, order, songs, weekCharacters, locked.
data/storymenu/     Story Mode menu characters.
data/lang/          Translations.
data/states/        HScript (.hx) for custom screens. data/config/states.json redirects screens.
images/icons/<name>/icon.png  Health icons.
music/ sounds/      .ogg only.
shaders/            .frag and .vert files.
scripts/global/     Scripts (.hx or .lua) that run in every song.
stages/             Stage scripts: <stage>.hx or <stage>.lua.

SONGS (songs/<id>/)
  meta.json               name, bpm, speed, player1, player2, stage, difficulties
  audio/Inst.ogg          Required.
  audio/Voices.ogg        Optional.
  charts/<difficulty>.json
  scripts/                Optional song scripts.

Delete any folder you do not use.
';

	public static function downloadsDir():String
		return #if android "/storage/emulated/0/Download/" #else Paths.modsDir() #end;

	public static function zips():Array<String> {
		var out:Array<String> = [];
		#if sys
		var dirs = [Paths.modsDir()];
		if (downloadsDir() != Paths.modsDir())
			dirs.push(downloadsDir());
		for (d in dirs)
			try {
				for (n in FileSystem.readDirectory(d))
					if (StringTools.endsWith(n.toLowerCase(), ".zip"))
						out.push(d + n);
			} catch (e:Dynamic) {}
		#end
		return out;
	}

	static function freeName(base:String):String {
		var name = base;
		var i = 2;
		#if sys
		while (FileSystem.exists(Paths.modsDir() + name))
			name = base + "-" + i++;
		#end
		return name;
	}

	/** "meta" vira o _polymod_meta.json. */
	public static function create(folder:String, meta:Dynamic):String {
		// tira o que o Android nao aceita em nome de pasta (e ponto no comeco)
		folder = StringTools.trim(~/^\.+/.replace(StringTools.trim(~/[^A-Za-z0-9 _.-]/g.replace(folder, "")), ""));
		var name = freeName(folder == "" ? "new-mod" : folder);
		#if sys
		var dir = Paths.modsDir() + name + "/";
		for (f in FOLDERS)
			if (!Paths.ensureDir(dir + f))
				throw "could not create " + f;
		File.saveContent(dir + "readme.txt", README);
		File.saveContent(dir + "data/songlist.json", "[]");
		File.saveContent(dir + ModInfo.META_FILE, haxe.Json.stringify(meta, null, "  "));
		#end
		return name;
	}

	public static function importZip(zip:String):String {
		var name = freeName(Path.withoutExtension(Path.withoutDirectory(zip)));
		#if sys
		var input = File.read(zip, true);
		var entries = Lambda.array(new Reader(input).read());
		input.close();

		// zip com uma pasta so por fora (MeuMod/data/...): tira ela
		var root:String = null;
		var strip = true;
		for (e in entries) {
			var i = e.fileName.indexOf("/");
			var first = i < 0 ? "" : e.fileName.substr(0, i);
			if (first == "" || (root != null && first != root))
				strip = false;
			root = first;
		}
		if (["data", "songs", "images", "music", "sounds", "scripts", "shaders", "stages"].indexOf(root) >= 0)
			strip = false;

		var dir = Paths.modsDir() + name + "/";
		Paths.ensureDir(dir);
		for (e in entries) {
			var path = StringTools.replace(e.fileName, "\\", "/");
			if (strip)
				path = path.substr(root.length + 1);
			// nada de sair da pasta do mod
			if (path == "" || StringTools.startsWith(path, "/") || path.split("/").indexOf("..") >= 0
				|| StringTools.endsWith(path, "/"))
				continue;
			Paths.ensureDir(Path.directory(dir + path));
			var bytes = Reader.unzip(e);
			File.saveBytes(dir + path, bytes);
		}
		#end
		return name;
	}
}

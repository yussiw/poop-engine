package states.editors;

import backend.Lang;

import backend.CharData;
import backend.Conductor;
import backend.Controls;
import backend.EventDefs;
import backend.Options;
import backend.Paths;
import backend.Song;
import backend.SongEvents;
import objects.Character;
import objects.HealthIcon;
import objects.Note;
import objects.Strum;
import states.PlayState;
import states.TransitionSubState;
import flixel.FlxG;
import haxe.ui.components.Button;
import ui.EditorTheme;
import ui.TextPrompt;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.input.keyboard.FlxKey;
import flixel.sound.FlxSound;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import haxe.Json;
import backend.EventDefs.EvField;
import openfl.geom.Rectangle;
import openfl.media.Sound;
#if sys
import sys.io.File;
#end

typedef EdNote = {step:Float, lane:Int, sus:Float, ch:Int};
typedef EdEvent = {step:Float, name:String, p:Array<Dynamic>};
typedef EdSlot = {id:String, dx:Float, dy:Float, ?pos:String};

typedef EdBtn = {
	ui:Button,
	x:Float,
	y:Float,
	w:Float,
	h:Float,
	cb:Void->Void,
	st:Int,
	tab:Int,
	en:Void->Bool,
	act:Bool,
	on:Bool
};
typedef EdTabText = {t:FlxSprite, tab:Int};

class EdTabs {
	public static inline var SONG:Int = 0;
	public static inline var SECTION:Int = 1;
	public static inline var EVENTS:Int = 2;
	public static inline var CAST:Int = 3;
	public static inline var CAMERA:Int = 4;
	public static inline var NOTE:Int = 5;
	public static inline var CHARTING:Int = 6;
	public static final ORDER:Array<Int> = [6, 3, 4, 2, 5, 1, 0];
	public static final NAMES:Array<String> = ["Chart", "Cast", "Camera", "Events", "Note", "Section", "Song"];
}
typedef EdPool = {arr:Array<FlxSprite>, grp:FlxTypedGroup<FlxSprite>, n:Int};
typedef EdSnap = {notes:Array<EdNote>, must:Array<Bool>, events:Array<EdEvent>, slots:Array<EdSlot>};
typedef EdExtra = {step:Float, arr:Array<Dynamic>};
typedef EdClip = {d:Float, lane:Int, sus:Float, ch:Int};
class ChartEditorState extends FlxState {
	public static var songId:String = "tutorial";
	public static var isNew:Bool = false;
	public static var newName:String = "New Song";

	static var rightTab:Int = 0;
	static var diff:String = "normal";
	var ghost:FlxSprite;
	var erasing:Bool = false;

	static inline var CELL:Int = 44;
	static inline var CAMW:Int = 36;
	static inline var CX:Int = 520;
	static inline var GY0:Int = 32;
	static inline var GH:Int = 656;
	static inline var PH:Int = 176;
	static inline var STEPS:Int = 16;
	static inline var LX:Int = 8;
	static inline var LW:Int = 134;
	static inline var RX:Int = 892;
	static inline var RW:Int = 368;
	static inline var SEEK_X:Int = 840;
	static inline var SEEK_W:Int = 26;
	static inline var EVW:Int = 25;
	static inline var C_BG:Int = 0xFF303030;
	static inline var C_PANEL:Int = 0xFF000000;
	static inline var C_BTN:Int = 0xFFAAAAAA;
	static inline var C_ACCENT:Int = 0xFFFFFFFF;
	static inline var C_ACCENT_DIM:Int = 0xFF1C1C1C;
	static inline var C_TEXT:Int = 0xFFFFFFFF;
	static inline var C_MUTED:Int = 0xFFAAAAAA;
	static inline var C_DANGER:Int = 0xFFFF7B72;
	static inline var C_SEL:Int = 0x8800CFFF;

	static final LANE_COLORS:Array<Int> = [0xFFC24B99, 0xFF00FFFF, 0xFF12FA05, 0xFFF9393F];
	static final SLOT_COLORS:Array<Int> = [0xFFFF7B72, 0xFF4C8DFF, 0xFFFFD84D, 0xFF3FB950, 0xFFD2A8FF, 0xFFFFA657, 0xFF39C5CF, 0xFFF778BA];
	static final QUANTS:Array<Int> = [4, 8, 12, 16, 24, 32, 48, 64];
	static var lastCamType:String = "Camera Position";
	static var lastEvType:String = "HUD Alpha";
	static final ZOOMS:Array<Float> = [0.75, 1.0, 1.25, 1.5];
	static final NUM_KEYS:Array<FlxKey> = [FlxKey.ONE, FlxKey.TWO, FlxKey.THREE, FlxKey.FOUR, FlxKey.FIVE, FlxKey.SIX, FlxKey.SEVEN, FlxKey.EIGHT];

	var songObj:Dynamic;
	var songName:String = "";
	var prompt:TextPrompt;
	var nameBtn:EdBtn;
	var bpmBtn:EdBtn;
	var speedBtn:EdBtn;
	var stageBtn:EdBtn;
	var bpm:Float = 102;
	var speed:Float = 2;
	var notes:Array<EdNote> = [];
	var extras:Array<EdExtra> = [];
	var events:Array<EdEvent> = [];
	var selEv:EdEvent = null;
	var slots:Array<EdSlot> = [];
	var selSlot:Int = 0;
	var segS:Array<Float> = [0];
	var segMs:Array<Float> = [0];
	var segB:Array<Float> = [102];
	var tagPool:EdPool;
	var evPool:EdPool;
	var evTexts:Array<FlxText> = [];
	var evTextN:Int = 0;
	var evTxtGrp:FlxTypedGroup<FlxText>;
	var evInfoTxt:FlxText;
	var evTypeBtn:EdBtn;
	var evRows:Array<EdBtn> = [];
	var pickBtn:EdBtn;
	var rowParts:Array<Array<EdBtn>> = [];
	var slotBtn:EdBtn;
	var charBtn:EdBtn;
	var posBtn:EdBtn;
	var dxBtn:EdBtn;
	var dyBtn:EdBtn;
	var slotSwatch:FlxSprite;
	var must:Array<Bool> = [true];
	var sel:Array<EdNote> = [];
	var clip:Array<EdClip> = [];
	var undoS:Array<EdSnap> = [];
	var redoS:Array<EdSnap> = [];

	var curT:Float = 0;
	var zoomIdx:Int = 1;
	var cw:Float = CELL;
	var gx:Float = CX - 4 * CELL;
	var quantIdx:Int = 3;
	var tool:Int = 0;
	var dirty:Bool = false;
	var exitArmed:Bool = false;
	var playing:Bool = false;
	var hasInst:Bool = false;
	var lastT:Float = 0;
	var songLenMs:Float = 60000;
	var mapDirty:Bool = true;
	var needRedraw:Bool = true;
	var metroOn:Bool = false;
	var hitOn:Bool = true;
	var voicesOn:Bool = true;
	var instOn:Bool = true;
	var inst:FlxSound;
	var voices:FlxSound;
	var hitSnd:Sound;
	var metroSnd:Sound;
	var grid:Array<FlxSprite> = [];
	var linePool:EdPool;
	var camPool:EdPool;
	var ringPool:EdPool;
	var susPool:EdPool;
	var camTexts:Array<FlxText> = [];
	var camTextN:Int = 0;
	var camTxtGrp:FlxTypedGroup<FlxText>;
	var heads:Array<Array<FlxSprite>> = [];
	var headN:Array<Int> = [];
	var headGrp:FlxTypedGroup<FlxSprite>;
	var strums:Array<Strum> = [];
	var strumW:Array<Float> = [];
	var hdrIcons:Array<HealthIcon> = [];
	var hdrLbls:Array<FlxText> = [];
	var playLine:FlxSprite;
	var boxSpr:FlxSprite;
	var mini:FlxSprite;
	var viewMark:FlxSprite;
	var btns:Array<EdBtn> = [];
	var tabTexts:Array<EdTabText> = [];
	var titleTxt:FlxText;
	var modTxt:FlxText;
	var timeTxt:FlxText;
	var infoTxt:FlxText;
	var statusTxt:FlxText;
	var playBtn:EdBtn;
	var snapBtn:EdBtn;
	var zoomBtn:EdBtn;
	var toolBtns:Array<EdBtn> = [];
	var tabBtns:Array<EdBtn> = [];
	var menuOpen:Int = -1;
	var menuHeads:Array<EdBtn> = [];
	var menuBoxes:Array<haxe.ui.containers.Box> = [];
	var metroBtn:EdBtn;
	var hitBtn:EdBtn;
	var voicesBtn:EdBtn;
	var instBtn:EdBtn;
	var focusBtn:EdBtn;
	var activeId:Int = -99;
	var px:Float = 0;
	var py:Float = 0;
	var pJust:Bool = false;
	var pHeld:Bool = false;
	var pUp:Bool = false;
	var gKind:Int = 0;
	var gMode:Int = 0;
	var gSX:Float = 0;
	var gSY:Float = 0;
	var gSCurT:Float = 0;
	var gNote:EdNote = null;
	var pressedBtn:EdBtn = null;
	var seekResume:Bool = false;
	var scrollVel:Float = 0;

	override function create():Void {
		super.create();
		EditorTheme.init();
		if (FlxG.sound.music != null)
			FlxG.sound.music.stop();
		var diffs = Song.difficulties(songId);
		if (diffs.indexOf(diff) < 0)
			diff = diffs.indexOf("normal") >= 0 ? "normal" : diffs[0];
		loadChart();
		Conductor.setBpm(bpm);
		hitSnd = Paths.sfx("menu/volume");
		metroSnd = Paths.sfx("tick");

		var bg = new FlxSprite(0, 0, Paths.image("menus/menuBG"));
		bg.setGraphicSize(FlxG.width, FlxG.height);
		bg.updateHitbox();
		bg.color = 0xFF2A2A2A; // bem escuro
		add(bg);

		var snd = Paths.audio(Song.audioPath(songId, "Inst"));
		hasInst = snd != null;
		if (snd == null)
			snd = Paths.music("freakyMenu");
		inst = FlxG.sound.load(snd);
		var vs = Paths.audio(Song.audioPath(songId, "Voices"));
		if (vs != null)
			voices = FlxG.sound.load(vs);

		makeGrid();
		linePool = mkPool();
		camPool = mkPool();
		camTxtGrp = new FlxTypedGroup<FlxText>();
		add(camTxtGrp);
		ringPool = mkPool();
		susPool = mkPool();
		for (i in 0...8) {
			var s = new Strum(0, 0, i % 4);
			strumW.push(s.frameWidth);
			s.alpha = 0.95;
			add(s);
			strums.push(s);
		}
		headGrp = new FlxTypedGroup<FlxSprite>();
		add(headGrp);
		tagPool = mkPool();
		evPool = mkPool();
		evTxtGrp = new FlxTypedGroup<FlxText>();
		add(evTxtGrp);
		for (i in 0...8) {
			heads.push([]);
			headN.push(0);
		}
		playLine = new FlxSprite(0, PH - 1).makeGraphic(1, 2, 0xFFE02020);
		playLine.alpha = 0.8;
		add(playLine);
		boxSpr = new FlxSprite(0, 0).makeGraphic(1, 1, 0xFFFFFFFF);
		boxSpr.color = C_ACCENT;
		boxSpr.alpha = 0.3;
		boxSpr.visible = false;
		add(boxSpr);
		ghost = new FlxSprite(0, 0).makeGraphic(1, 1, 0xFFFFFFFF);
		ghost.alpha = 0.18;
		ghost.visible = false;
		add(ghost);
		buildUi();
		prompt = new TextPrompt(EditorTheme.font);
		applyZoom();
		add(prompt);
		rebuildMap();
		setTime(0);
		var mod = Paths.currentMod();
		var dir = (mod == "" ? "<seu mod>" : mod) + "/songs/" + songId + "/";
		if (!hasInst)
			setStatus(Lang.tr("Sem Inst.ogg: usando a música do menu (102 BPM) só pra testar. Ponha Inst.ogg (e Voices.ogg) em mods/", "No Inst.ogg: using menu music (102 BPM) for testing. Put Inst.ogg (and Voices.ogg) in mods/") + dir);
		else
			setStatus(Lang.tr("Pronto. Toque na grade pra pôr/tirar notas, arraste no vazio pra rolar.", "Ready. Tap the grid to add/remove notes, drag empty space to scroll."));
	}

	function loadChart():Void {
		var raw:Dynamic = isNew ? null : (Song.isNew(songId) || Song.hasChart(songId, diff) ? Song.chart(songId, diff) : null);
		if (raw == null) {
			songObj = {
				song: newName,
				bpm: 102,
				speed: 2.0,
				player1: "bf",
				player2: "dad",
				stage: "default",
				notes: []
			};
		} else
			songObj = (raw.song != null && !Std.isOfType(raw.song, String)) ? raw.song : raw;

		songName = songObj.song != null ? Std.string(songObj.song) : songId;
		bpm = songObj.bpm != null ? songObj.bpm : 102;
		speed = songObj.speed != null ? songObj.speed : 2;

		slots = [
			{id: songObj.player2 != null ? Std.string(songObj.player2) : "dad", dx: 0, dy: 0, pos: songObj.player2Pos != null ? Std.string(songObj.player2Pos) : null},
			{id: songObj.player1 != null ? Std.string(songObj.player1) : "bf", dx: 0, dy: 0, pos: songObj.player1Pos != null ? Std.string(songObj.player1Pos) : null}
		];
		var exl:Array<Dynamic> = songObj.chars != null ? songObj.chars : [];
		for (c in exl) {
			var cdx:Float = c.dx != null ? c.dx : 0;
			var cdy:Float = c.dy != null ? c.dy : 0;
			slots.push({id: Std.string(c.id), dx: cdx, dy: cdy, pos: c.pos != null ? Std.string(c.pos) : null});
		}
		selSlot = 0;
		selEv = null;

		var loaded = isNew ? [] : SongEvents.load(songId, songObj, bpm);
		segS = [0];
		segMs = [0];
		segB = [bpm];
		for (e in loaded) {
			var nb = SongEvents.num(e.p[0], 0);
			if (e.name != "Change BPM" || nb <= 0)
				continue;
			var i = segS.length - 1;
			if (e.t <= segMs[i])
				segB[i] = nb;
			else {
				segS.push(segS[i] + (e.t - segMs[i]) * segB[i] / 15000);
				segMs.push(e.t);
				segB.push(nb);
			}
		}
		events = [for (e in loaded) {step: stepOfMs(e.t), name: e.name, p: e.p}];
		sortEvents();

		must = [];
		notes = [];
		extras = [];
		var secs:Array<Dynamic> = songObj.notes != null ? songObj.notes : [];
		for (sec in secs) {
			var m:Bool = sec.mustHitSection == true;
			must.push(m);
			var sn:Array<Dynamic> = sec.sectionNotes;
			if (sn == null)
				continue;
			for (n in sn) {
				var na:Array<Dynamic> = n;
				var t:Float = na[0];
				var st = stepOfMs(t);
				var lane = Std.int(na[1]);
				if (lane < 0 || lane > 7) {
					extras.push({step: st, arr: na});
					continue;
				}
				var isP = lane < 4 ? m : !m;
				var sus:Float = (na[2] != null && na[2] > 0) ? stepOfMs(t + na[2]) - st : 0;
				var ch:Int = (na.length > 3 && na[3] != null) ? Std.int(na[3]) : -1;
				notes.push({step: st, lane: (isP ? 4 : 0) + lane % 4, sus: sus, ch: ch});
			}
		}
		if (must.length == 0)
			must.push(true);
		rebuildSegs();
	}
	function stepMs():Float
		return 60000 / bpm / 4;
	function stepH():Float
		return cw;

	function snapStep():Float
		return STEPS / QUANTS[quantIdx];

	function curStep():Float
		return stepOfMs(curT);

	function msOfStep(st:Float):Float {
		var i = segS.length - 1;
		while (i > 0 && segS[i] > st)
			i--;
		return segMs[i] + (st - segS[i]) * 15000 / segB[i];
	}

	function stepOfMs(t:Float):Float {
		var i = segMs.length - 1;
		while (i > 0 && segMs[i] > t)
			i--;
		return segS[i] + (t - segMs[i]) * segB[i] / 15000;
	}

	function sortEvents():Void
		haxe.ds.ArraySort.sort(events, function(a:EdEvent, b:EdEvent) return a.step < b.step ? -1 : (a.step > b.step ? 1 : 0));

	function rebuildSegs():Void {
		segS = [0];
		segMs = [0];
		segB = [bpm];
		var bs = events.filter(function(e:EdEvent) return e.name == "Change BPM");
		bs.sort(function(a:EdEvent, b:EdEvent) return a.step < b.step ? -1 : (a.step > b.step ? 1 : 0));
		for (e in bs) {
			var nb = SongEvents.num(e.p[0], 0);
			if (Math.isNaN(nb) || nb <= 0)
				continue;
			var i = segS.length - 1;
			if (e.step <= segS[i])
				segB[i] = nb;
			else {
				segMs.push(segMs[i] + (e.step - segS[i]) * 15000 / segB[i]);
				segS.push(e.step);
				segB.push(nb);
			}
		}
	}
	function yOfStep(s:Float):Float
		return PH + (s - curStep()) * stepH();

	function stepOfY(y:Float):Float
		return curStep() + (y - PH) / stepH();

	function snapRound(v:Float):Float {
		var ss = snapStep();
		return Math.round(v / ss) * ss;
	}

	function snapFloor(v:Float):Float {
		var ss = snapStep();
		return Math.floor(v / ss + 0.0001) * ss;
	}
	function onSnap(s:Float):Bool {
		var r = s / snapStep();
		return Math.abs(r - Math.round(r)) < 0.001;
	}

	function mustAt(sec:Int):Bool
		return sec < must.length ? must[sec] : must[must.length - 1];
	function ensureSection(i:Int):Void {
		while (must.length <= i)
			must.push(must[must.length - 1]);
	}

	function curSection():Int
		return Std.int(Math.max(0, Math.floor(curStep() / STEPS)));

	function applyZoom():Void {
		cw = CELL * ZOOMS[zoomIdx];
		gx = CX - 4 * cw;
		for (i in 0...8) {
			var s = strums[i];
			var k = (cw - 2) / strumW[i];
			s.scale.set(k, k);
			s.updateHitbox();
			s.setPosition(gx + i * cw + cw / 2 - s.width / 2, PH + cw / 2 - s.height / 2);
		}
		for (i in 0...2) {
			var c = gx + (i * 4 + 2) * cw;
			hdrIcons[i].setPosition(c - 46, GY0 + 6);
			hdrLbls[i].setPosition(c - 18, GY0 + 10);
		}
		playLine.setGraphicSize(CAMW + 8 * cw, 2);
		playLine.updateHitbox();
		playLine.setPosition(gx - CAMW, PH - 1);
		needRedraw = true;
	}
	function mkPool():EdPool {
		var g = new FlxTypedGroup<FlxSprite>();
		add(g);
		return {arr: [], grp: g, n: 0};
	}

	function poolBegin(p:EdPool):Void
		p.n = 0;

	function poolRect(p:EdPool, x:Float, y:Float, w:Float, h:Float, col:Int):Void {
		var s:FlxSprite;
		if (p.n >= p.arr.length) {
			s = new FlxSprite().makeGraphic(1, 1, 0xFFFFFFFF);
			s.active = false;
			p.grp.add(s);
			p.arr.push(s);
		} else
			s = p.arr[p.n];
		p.n++;
		s.visible = true;
		s.color = col & 0xFFFFFF;
		s.alpha = ((col >>> 24) & 0xFF) / 255;
		s.setGraphicSize(Math.max(1, w), Math.max(1, h));
		s.updateHitbox();
		s.setPosition(x, y);
	}
	function poolEnd(p:EdPool):Void {
		for (i in p.n...p.arr.length)
			p.arr[i].visible = false;
	}
	function getCamText():FlxText {
		var t:FlxText;
		if (camTextN >= camTexts.length) {
			t = new FlxText(0, 0, CAMW, "", 11);
			t.setFormat(EditorTheme.font, EditorTheme.fontSize(11), C_TEXT, FlxTextAlign.CENTER);
			t.antialiasing = false;
			camTxtGrp.add(t);
			camTexts.push(t);
		} else
			t = camTexts[camTextN];
		camTextN++;
		t.visible = true;
		return t;
	}

	function getHead(lane:Int):FlxSprite {
		var arr = heads[lane];
		var i = headN[lane]++;
		if (i >= arr.length) {
			var s = new FlxSprite();
			var f = Paths.sparrow("game/notes/default");
			if (f != null) {
				s.frames = f;
				s.animation.addByPrefix("n", Note.COLORS[lane % 4] + "0", 24, true);
				s.animation.play("n");
			} else
				s.makeGraphic(20, 20, LANE_COLORS[lane % 4]);
			s.antialiasing = Options.antialiasing;
			headGrp.add(s);
			arr.push(s);
		}
		var h = arr[i];
		h.visible = true;
		return h;
	}
	function makeGrid():Void {
		// quadro 0 = seção atual (clara), quadro 1 = as outras (escuras); 1 pixel por casa
		var bmp = new openfl.display.BitmapData(16, STEPS, false, 0);
		for (y in 0...STEPS)
			for (x in 0...16) {
				var odd = ((x % 8 + y) % 2) == 0;
				bmp.setPixel32(x, y, x < 8 ? (odd ? 0xFFDFDFDF : 0xFFBFBFBF) : (odd ? 0xFF5F5F5F : 0xFF4A4A4A));
			}
		grid = [];
		for (i in 0...6) {
			var g = new FlxSprite().loadGraphic(bmp, true, 8, STEPS);
			g.antialiasing = false;
			g.active = false;
			g.visible = false;
			add(g);
			grid.push(g);
		}
	}

	function redraw():Void {
		needRedraw = false;
		var sh = stepH();
		var cs = curStep();
		var topStep = cs - (PH - GY0) / sh;
		var botStep = cs + (GY0 + GH - PH) / sh;
		var gw = 8 * cw;
		// uma imagem por seção em vez de um sprite por quadradinho
		var curSecNow = curSection();
		var first = Std.int(Math.max(0, Math.floor(topStep / STEPS)));
		for (i in 0...grid.length) {
			var g = grid[i];
			var sec = first + i;
			g.visible = sec * STEPS <= botStep;
			if (!g.visible)
				continue;
			g.animation.frameIndex = sec == curSecNow ? 0 : 1;
			g.setGraphicSize(gw, STEPS * sh);
			g.updateHitbox();
			g.setPosition(gx, yOfStep(sec * STEPS));
		}
		poolBegin(linePool);
		for (i in 0...9) {
			if (i == 4)
				poolRect(linePool, gx + i * cw - 1, GY0 - 40, 2, GH + 80, 0xFF000000);
			else
				poolRect(linePool, gx + i * cw, GY0 - 40, 1, GH + 80, 0x33000000);
		}
		var s0 = Math.floor(topStep);
		var s1 = Math.ceil(botStep);
		for (i in s0...(s1 + 1)) {
			if (i < 0)
				continue;
			var y = yOfStep(i);
			if (i % STEPS == 0)
				poolRect(linePool, gx, y - 1, gw, 2, 0xFF000000);
			else if (i % 4 == 0)
				poolRect(linePool, gx, y, gw, 1, 0x66000000);
			else
				poolRect(linePool, gx, y, gw, 1, 0x22000000);
		}
		var ss = snapStep();
		if (Math.abs(ss - 1) > 0.001) {
			var k0 = Math.floor(topStep / ss);
			var k1 = Math.ceil(botStep / ss);
			for (k in k0...(k1 + 1)) {
				var st = k * ss;
				if (st < 0)
					continue;
				if (ss < 1 && Math.abs(st - Math.round(st)) < 0.001)
					continue;
				poolRect(linePool, gx, yOfStep(st), gw, 1, ss < 1 ? 0xFF22252F : 0xFF5A6078);
			}
		}
		poolEnd(linePool);
		poolBegin(camPool);
		camTextN = 0;
		var sc0 = Std.int(Math.max(0, Math.floor(topStep / STEPS)));
		var sc1 = Math.floor(botStep / STEPS);
		for (s in sc0...(sc1 + 1)) {
			var m = mustAt(s);
			var y = yOfStep(s * STEPS);
			var h = STEPS * sh;
			poolRect(camPool, gx - CAMW + 2, y + 2, CAMW - 4, h - 4, m ? 0xFF223F66 : 0xFF5A2A45);
			var t = getCamText();
			t.text = (s + 1) + "\n" + (m ? "BF" : "OPP");
			var ty = Math.max(y + 6, GY0 + 6);
			ty = Math.min(ty, y + h - 32);
			t.setPosition(gx - CAMW, ty);
		}
		poolEnd(camPool);
		for (i in camTextN...camTexts.length)
			camTexts[i].visible = false;
		poolBegin(ringPool);
		poolBegin(susPool);
		poolBegin(tagPool);
		for (i in 0...8)
			headN[i] = 0;
		var size = cw - 2;
		var bw = Math.max(6, cw * 0.22);
		for (n in notes) {
			var y = yOfStep(n.step);
			var yEnd = n.sus > 0 ? yOfStep(n.step + n.sus) : y;
			if (yEnd + sh < GY0 - 4 || y > GY0 + GH + 4)
				continue;
			var cx = gx + n.lane * cw + cw / 2;
			var cy = y + cw / 2;
			var rgb = LANE_COLORS[n.lane % 4] & 0xFFFFFF;
			if (n.sus > 0) {
				var y1 = yEnd + cw / 2;
				poolRect(susPool, cx - bw / 2, cy, bw, y1 - cy, 0xCC000000 | rgb);
				poolRect(susPool, cx - bw, y1 - 3, bw * 2, 3, 0xFF000000 | rgb);
			}
			if (sel.indexOf(n) >= 0)
				poolRect(ringPool, gx + n.lane * cw, y, cw, cw, C_SEL);
			if (n.ch >= 0)
				poolRect(tagPool, gx + n.lane * cw + 1, y + 1, 10, 10, SLOT_COLORS[n.ch % SLOT_COLORS.length]);
			var hd = getHead(n.lane);
			var k = size / hd.frameWidth;
			hd.scale.set(k, k);
			hd.updateHitbox();
			hd.setPosition(cx - hd.width / 2, cy - hd.height / 2);
		}
		poolEnd(ringPool);
		poolEnd(susPool);
		poolEnd(tagPool);
		for (l in 0...8)
			for (i in headN[l]...heads[l].length)
				heads[l][i].visible = false;
		poolBegin(evPool);
		evTextN = 0;
		var ebh = Math.max(14, Math.min(cw - 4, 24));
		var stacks:Map<Int, Int> = new Map();
		for (ev in events) {
			var strip = SongEvents.isCam(ev.name) ? 0 : 1;
			var exx = stripX(strip);
			var ek = Math.round(ev.step * 100) * 2 + strip;
			var kk = stacks.exists(ek) ? stacks.get(ek) : 0;
			stacks.set(ek, kk + 1);
			var ey = yOfStep(ev.step) + kk * (ebh + 1);
			if (ey + ebh < GY0 - 4 || ey > GY0 + GH + 4)
				continue;
			var ed = EventDefs.get(ev.name);
			var ecol:Int = ed != null ? ed.color : 0xFF888888;
			if (kk == 0)
				poolRect(evPool, gx, yOfStep(ev.step) - 1, gw, 2, (ecol & 0xFFFFFF) | 0x66000000);
			if (ev == selEv)
				poolRect(evPool, exx - 2, ey - 2, EVW + 4, ebh + 4, 0xFFFFD84D);
			poolRect(evPool, exx, ey, EVW, ebh, ecol);
			var et = getEvText();
			et.text = ed != null ? ed.short : "?";
			et.setPosition(exx, ey + (ebh - et.height) / 2);
		}
		poolEnd(evPool);
		for (i in evTextN...evTexts.length)
			evTexts[i].visible = false;
		var topT = msOfStep(topStep);
		var spanT = msOfStep(botStep) - topT;
		viewMark.setGraphicSize(SEEK_W - 2, Math.max(4, spanT / songLenMs * GH));
		viewMark.updateHitbox();
		viewMark.setPosition(SEEK_X + 1, GY0 + Math.max(0, Math.min(1, topT / songLenMs)) * GH);
	}
	function rebuildMap():Void {
		mapDirty = false;
		var lastMs = 0.0;
		var sm = stepMs();
		for (n in notes)
			lastMs = Math.max(lastMs, msOfStep(n.step + n.sus));
		for (e in events)
			lastMs = Math.max(lastMs, msOfStep(e.step));
		var len = inst != null ? inst.length : 0;
		songLenMs = Math.max(Math.max(len, lastMs + STEPS * sm * 2), STEPS * sm * 4);
		var bd = mini.pixels;
		bd.fillRect(new Rectangle(0, 0, bd.width, bd.height), C_PANEL);
		for (n in notes) {
			var y = Std.int(Math.min(GH - 2, msOfStep(n.step) / songLenMs * GH));
			bd.fillRect(new Rectangle(2 + n.lane * 3, y, 2, 2), LANE_COLORS[n.lane % 4]);
		}
		mini.dirty = true;
	}

	function mk(x:Float, y:Float, w:Float, h:Float, text:String, cb:Void->Void, st:Int = 0, size:Int = 15, tab:Int = -1):EdBtn {
		var button = EditorTheme.button(x, y, w, h, text, 13);
		add(button);
		var b:EdBtn = {
			ui: button,
			x: x,
			y: y,
			w: w,
			h: h,
			cb: cb,
			st: st,
			tab: tab,
			en: null,
			act: false,
			on: true
		};
		btns.push(b);
		return b;
	}
	function enableWhen(b:EdBtn, f:Void->Bool):EdBtn {
		b.en = f;
		return b;
	}

	function panel(x:Float, y:Float, w:Float, h:Float, color:Int):FlxSprite {
		var s = new FlxSprite().makeGraphic(1, 1, 0xFFFFFFFF);
		s.setGraphicSize(w, h);
		s.updateHitbox();
		s.setPosition(x, y);
		s.color = color & 0xFFFFFF;
		s.alpha = ((color >>> 24) & 0xFF) / 255;
		add(s);
		return s;
	}
	function label(x:Float, y:Float, w:Float, size:Int, color:Int, align:FlxTextAlign, tab:Int = -1):FlxText {
		var t = new FlxText(x, y, w, "", size);
		t.setFormat(EditorTheme.font, EditorTheme.fontSize(size), color, align);
		t.antialiasing = false;
		add(t);
		if (tab >= 0)
			tabTexts.push({t: t, tab: tab});
		return t;
	}
	function charIcon(id:Dynamic):String {
		var cj:Dynamic = id != null ? CharData.load(Std.string(id)) : null;
		return (cj != null && cj.icon != null) ? Std.string(cj.icon) : "face";
	}
	function buildUi():Void {
		// ---------- molduras: barra de cima/baixo e as duas caixas da direita (como a Psych) ----------
		panel(0, 0, FlxG.width, GY0, 0x99000000);
		panel(0, GY0 + GH, FlxG.width, FlxG.height - GY0 - GH, 0x99000000);
		add(EditorTheme.panel(RX - 12, 68, RW + 24, 432));
		add(EditorTheme.panel(RX - 12, 510, RW + 24, 170));
		panel(RX - 12, 510, RW + 24, 22, 0xFFFFFFFF);
		label(RX, 514, 200, 12, 0xFF000000, FlxTextAlign.LEFT).text = "Information";

		function header(x:Float, y:Float, w:Float, text:String, tab:Int = -1):Void
			label(x, y, w, 12, C_TEXT, FlxTextAlign.LEFT, tab).text = text;

		// ---------- menu File / Edit / View ----------
		var mn = ["File", "Edit", "View"];
		var mxs = [8.0, 72.0, 136.0];
		var hasDiff = Song.difficulties(songId).length > 1;
		var mcnt = [3, 5, hasDiff ? 5 : 4];
		menuHeads = [];
		for (i in 0...3) {
			var mi = i;
			menuHeads.push(mk(mxs[i], 4, 60, 24, mn[i], function() setMenu(menuOpen == mi ? -1 : mi), 3));
		}
		menuBoxes = [];
		for (i in 0...3) {
			var mb = EditorTheme.panel(mxs[i], GY0, 170, mcnt[i] * 26 + 10);
			mb.hidden = true;
			add(mb);
			menuBoxes.push(mb);
		}
		function item(m:Int, i:Int, text:String, act:Void->Void, ?en:Void->Bool):Void {
			var b = mk(mxs[m] + 4, GY0 + 4 + i * 26, 162, 24, text, function() {
				setMenu(-1);
				act();
			}, 0, 13, 100 + m);
			if (en != null)
				enableWhen(b, en);
		}
		item(0, 0, "Save", function() {
			save();
		});
		item(0, 1, "Test song", testSong);
		item(0, 2, "Back", leave);
		item(1, 0, "Undo", undo, function() return undoS.length > 0);
		item(1, 1, "Redo", redo, function() return redoS.length > 0);
		item(1, 2, "Copy", copySel, function() return sel.length > 0);
		item(1, 3, "Paste", pasteSel, function() return clip.length > 0);
		item(1, 4, "Delete", deleteSel, function() return sel.length > 0);
		item(2, 0, "Zoom in", function() changeZoom(1));
		item(2, 1, "Zoom out", function() changeZoom(-1));
		item(2, 2, "Snap finer", function() changeQuant(1));
		item(2, 3, "Snap coarser", function() changeQuant(-1));
		if (hasDiff)
			item(2, 4, "Difficulty: " + diff.toUpperCase(), nextDiff);

		// ---------- barra de cima ----------
		enableWhen(mk(212, 4, 50, 24, "Undo", undo), function() return undoS.length > 0);
		enableWhen(mk(266, 4, 50, 24, "Redo", redo), function() return redoS.length > 0);
		titleTxt = label(336, 9, 360, 13, C_TEXT, FlxTextAlign.LEFT);
		modTxt = label(700, 11, 420, 11, C_MUTED, FlxTextAlign.RIGHT);
		mk(1136, 4, 60, 24, "Save", function() {
			save();
		});
		mk(1200, 4, 72, 24, "Test", testSong, 1);
		var names = ["Opponent", "Player"];
		var ids = [slots[0].id, slots[1].id];
		for (i in 0...2) {
			var ic = new HealthIcon(charIcon(ids[i]), false);
			ic.setGraphicSize(24, 24);
			ic.updateHitbox();
			add(ic);
			hdrIcons.push(ic);
			var l = label(0, 0, 100, 13, C_TEXT, FlxTextAlign.LEFT);
			l.text = names[i];
			hdrLbls.push(l);
		}

		// ---------- barra de baixo: reproducao ----------
		var ty = GY0 + GH + 4;
		mk(8, ty, 50, 24, "Start", function() navTo(0));
		mk(62, ty, 44, 24, "‹‹", function() navSection(-1));
		playBtn = mk(110, ty, 80, 24, "Play", togglePlay, 1);
		mk(194, ty, 44, 24, "››", function() navSection(1));
		timeTxt = label(252, ty + 5, 200, 14, C_TEXT, FlxTextAlign.LEFT);
		statusTxt = label(470, ty + 6, 790, 12, C_MUTED, FlxTextAlign.LEFT);

		// ---------- caixa com abas (direita) ----------
		tabBtns = [];
		for (i in 0...7) {
			var tid = EdTabs.ORDER[i];
			var tb = mk(RX - 12 + i * 56, 68, 55, 24, EdTabs.NAMES[i], function() setRightTab(tid), 3);
			tb.ui.customStyle.fontSize = EditorTheme.fontSize(11);
			tb.ui.invalidateComponentStyle();
			tabBtns.push(tb);
		}
		infoTxt = label(RX, 542, RW, 13, C_TEXT, FlxTextAlign.LEFT);

		// aba CHARTING
		header(RX, 104, RW, "Tool:", EdTabs.CHARTING);
		var tn = ["Note", "Select", "Box"];
		var w3 = (RW - 12) / 3;
		for (i in 0...3) {
			var ti = i;
			toolBtns.push(mk(RX + i * (w3 + 6), 122, w3, 28, tn[i], function() setTool(ti), 3, 13, EdTabs.CHARTING));
		}
		header(RX, 162, RW, "Snap:", EdTabs.CHARTING);
		snapBtn = triRow(180, EdTabs.CHARTING, function() changeQuant(-1), function() changeQuant(1));
		header(RX, 218, RW, "Zoom:", EdTabs.CHARTING);
		zoomBtn = triRow(236, EdTabs.CHARTING, function() changeZoom(-1), function() changeZoom(1));
		header(RX, 274, RW, "Audio:", EdTabs.CHARTING);
		var hw = (RW - 6) / 2;
		instBtn = mk(RX, 292, hw, 28, "", function() {
			instOn = !instOn;
			applyVolumes();
		}, 4, 13, EdTabs.CHARTING);
		voicesBtn = mk(RX + hw + 6, 292, hw, 28, "", function() {
			voicesOn = !voicesOn;
			applyVolumes();
		}, 4, 13, EdTabs.CHARTING);
		metroBtn = mk(RX, 326, hw, 28, "", function() {
			metroOn = !metroOn;
		}, 4, 13, EdTabs.CHARTING);
		hitBtn = mk(RX + hw + 6, 326, hw, 28, "", function() {
			hitOn = !hitOn;
		}, 4, 13, EdTabs.CHARTING);

		// aba SONG (toque no valor pra digitar)
		var hw2 = RW - 64;
		header(RX, 104, RW, Lang.tr("Nome da música:", "Song name:"), EdTabs.SONG);
		nameBtn = mk(RX, 122, RW, 28, "", editName, 4, 13, EdTabs.SONG);
		header(RX, 160, RW, "BPM:", EdTabs.SONG);
		bpmBtn = triRow(178, EdTabs.SONG, function() changeBpm(-1), function() changeBpm(1));
		bpmBtn.cb = editBpm;
		header(RX, 216, RW, "Scroll speed:", EdTabs.SONG);
		speedBtn = triRow(234, EdTabs.SONG, function() changeSpeed(-0.1), function() changeSpeed(0.1));
		speedBtn.cb = editSpeed;
		header(RX, 272, RW, "Stage:", EdTabs.SONG);
		stageBtn = mk(RX, 290, RW, 28, "", editStage, 4, 13, EdTabs.SONG);
		if (hasDiff) {
			header(RX, 328, RW, "Difficulty:", EdTabs.SONG);
			mk(RX, 346, RW, 28, diff.toUpperCase() + "  ›", nextDiff, 0, 13, EdTabs.SONG);
		}

		// aba SECTION
		header(RX, 104, RW, "Camera focus:", EdTabs.SECTION);
		focusBtn = mk(RX, 122, RW, 28, "", toggleFocusHere, 0, 13, EdTabs.SECTION);
		header(RX, 162, RW, "Copy:", EdTabs.SECTION);
		enableWhen(mk(RX, 180, RW, 28, "Copy previous section", copyPrev, 0, 13, EdTabs.SECTION), function() return curSection() > 0);
		header(RX, 220, RW, "This section:", EdTabs.SECTION);
		mk(RX, 238, hw, 28, "Select all", selectSection, 0, 13, EdTabs.SECTION);
		mk(RX + hw + 6, 238, hw, 28, "Clear", clearSection, 2, 13, EdTabs.SECTION);

		// aba NOTE
		header(RX, 104, RW, "Clipboard:", EdTabs.NOTE);
		enableWhen(mk(RX, 122, w3, 28, "Copy", copySel, 0, 13, EdTabs.NOTE), function() return sel.length > 0);
		enableWhen(mk(RX + w3 + 6, 122, w3, 28, "Paste", pasteSel, 0, 13, EdTabs.NOTE), function() return clip.length > 0);
		enableWhen(mk(RX + 2 * (w3 + 6), 122, w3, 28, "Delete", deleteSel, 2, 13, EdTabs.NOTE), function() return sel.length > 0);
		header(RX, 162, RW, "Move selection:", EdTabs.NOTE);
		var bw = (RW - 18) / 4;
		var mv = ["↑", "↓", "←", "→"];
		for (i in 0...4) {
			var mi = i;
			enableWhen(mk(RX + i * (bw + 6), 180, bw, 28, mv[i], function() {
				if (mi == 0)
					moveSel(-snapStep(), 0);
				else if (mi == 1)
					moveSel(snapStep(), 0);
				else
					moveSel(0, mi == 2 ? -1 : 1);
			}, 0, 15, EdTabs.NOTE), function() return sel.length > 0);
		}
		label(RX, 220, RW, 11, C_MUTED, FlxTextAlign.LEFT, EdTabs.NOTE).text = "Up/Down moves by the current snap, Left/Right changes column.";

		// abas EVENTS e CAST (conteudo original)
		evInfoTxt = label(RX, 100, RW, 11, C_TEXT, FlxTextAlign.LEFT, 2);
		var hasEv = function() return selEv != null;
		mk(RX, 134, 64, 28, "‹ Ev.", function() evNav(-1), 0, 13, 2);
		mk(RX + 70, 134, 112, 28, "+ Add", function() addEventAt(snapRound(curStep()), rightTab == EdTabs.CAMERA), 1, 14, 2);
		mk(RX + 188, 134, 64, 28, "Ev. ›", function() evNav(1), 0, 13, 2);
		pickBtn = enableWhen(mk(RX + 258, 134, RW - 258, 28, "Mirar", pickCamera, 1, 13, 2), canPick);
		evTypeBtn = triRow(166, 2, function() evCycleType(-1), function() evCycleType(1), hasEv);
		evRows = [for (i in 0...8) evRow(198 + i * 30, i)];
		var third = (RW - 16) / 3;
		enableWhen(mk(RX, 440, third, 28, "Move ↑", function() evMove(-1), 0, 14, 2), hasEv);
		enableWhen(mk(RX + third + 8, 440, third, 28, "Move ↓", function() evMove(1), 0, 14, 2), hasEv);
		enableWhen(mk(RX + 2 * (third + 8), 440, third, 28, Lang.tr("Apagar", "Delete"), deleteEv, 2, 14, 2), hasEv);
		label(RX, 474, RW, 11, C_MUTED, FlxTextAlign.LEFT, 2).text = Lang.tr("Faixas à direita: 1ª câmera, 2ª outros eventos.", "Right lanes: 1st camera, 2nd other events.");

		label(RX, 104, RW, 11, C_MUTED, FlxTextAlign.LEFT, 3).text = "SLOT (color = note corner mark)";
		slotSwatch = panel(RX + RW - 20, 103, 20, 12, 0xFFFFFFFF);
		slotBtn = triRow(120, 3, function() castStepSlot(-1), function() castStepSlot(1));
		label(RX, 152, RW, 11, C_MUTED, FlxTextAlign.LEFT, 3).text = "SLOT CHARACTER";
		charBtn = triRow(166, 3, function() castStepChar(-1), function() castStepChar(1));
		charBtn.cb = editChar;
		label(RX, 198, RW, 11, C_MUTED, FlxTextAlign.LEFT, 3).text = "STAGE POINT (dad / bf / gf)";
		posBtn = triRow(212, 3, function() castStepPos(-1), function() castStepPos(1));
		var isExtra = function() return selSlot >= 2;
		label(RX, 244, RW, 11, C_MUTED, FlxTextAlign.LEFT, 3).text = "X / Y OFFSET (slot 3+)";
		dxBtn = triRow(258, 3, function() castMove(0, -20), function() castMove(0, 20), isExtra);
		dxBtn.cb = function() editOffset(0);
		dyBtn = triRow(288, 3, function() castMove(1, -20), function() castMove(1, 20), isExtra);
		dyBtn.cb = function() editOffset(1);
		var half = (RW - 8) / 2;
		enableWhen(mk(RX, 322, half, 28, "+ Add slot", castAdd, 1, 14, 3), function() return slots.length < 8);
		enableWhen(mk(RX + half + 8, 322, half, 28, "Remove slot", castRemove, 2, 14, 3), isExtra);
		label(RX, 356, RW, 11, C_MUTED, FlxTextAlign.LEFT, 3).text = "WHO SINGS THE NOTES";
		enableWhen(mk(RX, 370, RW, 28, "Assign to selection", function() assignNotes(sel, selSlot), 0, 13, 3), function() return sel.length > 0);
		mk(RX, 400, RW, 28, "Assign to section", function() assignNotes(notesInSection(curSection()), selSlot), 0, 13, 3);
		enableWhen(mk(RX, 430, RW, 28, "Reset selection", function() assignNotes(sel, -1), 0, 13, 3), function() return sel.length > 0);
		label(RX, 464, RW, 11, C_MUTED, FlxTextAlign.LEFT, 3).text = "Unassigned notes use the side's Player/Opponent.";
		setRightTab(rightTab);
		setMenu(-1);

		mini = new FlxSprite(SEEK_X, GY0).makeGraphic(SEEK_W, GH, C_PANEL, true);
		add(mini);
		viewMark = new FlxSprite(SEEK_X, GY0).makeGraphic(1, 1, 0xFFFFFFFF);
		viewMark.alpha = 0.3;
		add(viewMark);
	}

	override function destroy():Void {
		EditorTheme.release();
		super.destroy();
	}

	function setMenu(m:Int):Void {
		menuOpen = m;
		for (b in btns)
			if (b.tab >= 100)
				b.on = b.tab == 100 + m;
		for (i in 0...menuBoxes.length)
			menuBoxes[i].hidden = i != m;
	}

	function setRightTab(i:Int):Void {
		rightTab = i;
		var shown = i == EdTabs.CAMERA ? EdTabs.EVENTS : i; // Camera usa os mesmos campos de Events
		for (b in btns)
			if (b.tab >= 0 && b.tab < 100)
				b.on = b.tab == shown;
		for (t in tabTexts)
			t.t.visible = t.tab == shown;
		if (slotSwatch != null)
			slotSwatch.visible = i == EdTabs.CAST;
		if ((i == EdTabs.CAMERA || i == EdTabs.EVENTS) && selEv != null && SongEvents.isCam(selEv.name) != (i == EdTabs.CAMERA))
			selEv = null;
		needRedraw = true;
	}

	function playSnd(snd:Sound, vol:Float):Void {
		if (snd != null)
			FlxG.sound.play(snd, vol);
	}

	function setStatus(msg:String, warn:Bool = false):Void {
		statusTxt.text = msg;
		statusTxt.color = warn ? C_DANGER : C_MUTED;
	}

	function fmtTime(ms:Float):String {
		var m = Math.floor(ms / 60000);
		var s = Math.floor(ms / 1000) % 60;
		var d = Math.floor(ms / 100) % 10;
		return m + ":" + (s < 10 ? "0" : "") + s + "." + d;
	}
	function shortName(s:String, max:Int):String
		return s.length > max ? s.substr(0, max - 1) + "…" : s;

	function onOff(b:Bool, name:String):String
		return (b ? "●  " : "○  ") + name;

	function paintBtn(b:EdBtn):Void {
		if (b.ui.hidden == b.on)
			b.ui.hidden = !b.on;
		if (!b.on)
			return;
		var kind = switch (b.st) {
			case 1: "primary";
			case 2: "danger";
			case 3: b.act ? "active" : "muted";
			case 4: b.act ? "toggled" : "muted";
			default: "";
		}
		EditorTheme.setKind(b.ui, kind);
		var a:Float = (b.en == null || b.en()) ? 1 : 0.35;
		if (b == pressedBtn)
			a = 0.65;
		if (b.ui.opacity != a)
			b.ui.opacity = a;
	}

	function updateHud():Void {
		var sec = curSection();
		var mod = Paths.currentMod();
		titleTxt.text = shortName(songName, 30) + (dirty ? "  ●" : "");
		modTxt.text = mod == "" ? Lang.tr("Sem mod (não dá pra salvar)", "No mod (can't save)") : "";
		timeTxt.text = fmtTime(curT) + " / " + fmtTime(songLenMs);
		infoTxt.text = "Step  " + Math.floor(curStep()) + "\nBeat  " + Math.floor(curStep() / 4) + "\nSection  " + (sec + 1) + "\nBPM  " + (Math.round(bpm * 100) / 100) + "\nNotes  " + notes.length
			+ (sel.length > 0 ? "\nSelected  " + sel.length : "");
		EditorTheme.setText(nameBtn.ui, songName);
		EditorTheme.setText(bpmBtn.ui, Std.string(Math.round(bpm * 100) / 100));
		EditorTheme.setText(speedBtn.ui, Std.string(Math.round(speed * 100) / 100));
		EditorTheme.setText(stageBtn.ui, songObj.stage != null ? Std.string(songObj.stage) : "default");
		for (bb in [nameBtn, bpmBtn, speedBtn, stageBtn])
			bb.act = true;
		EditorTheme.setText(snapBtn.ui, "Snap 1/" + QUANTS[quantIdx]);
		EditorTheme.setText(zoomBtn.ui, "Zoom " + Math.round(ZOOMS[zoomIdx] * 100) + "%");
		EditorTheme.setText(focusBtn.ui, "Camera: " + (mustAt(sec) ? "Player" : "Opponent"));
		EditorTheme.setText(playBtn.ui, playing ? "Pause" : "Play");
		EditorTheme.setText(metroBtn.ui, onOff(metroOn, "Metronome"));
		EditorTheme.setText(hitBtn.ui, onOff(hitOn, "Note sounds"));
		EditorTheme.setText(voicesBtn.ui, onOff(voicesOn, "Voices"));
		EditorTheme.setText(instBtn.ui, onOff(instOn, "Instrumental"));
		metroBtn.act = metroOn;
		hitBtn.act = hitOn;
		voicesBtn.act = voicesOn;
		instBtn.act = instOn;
		for (i in 0...toolBtns.length)
			toolBtns[i].act = tool == i;
		for (i in 0...tabBtns.length)
			tabBtns[i].act = rightTab == EdTabs.ORDER[i];
		for (i in 0...menuHeads.length)
			menuHeads[i].act = menuOpen == i;
		var ed = selEv != null ? EventDefs.get(selEv.name) : null;
		var camTab = rightTab == EdTabs.CAMERA;
		var total = 0;
		for (e in events)
			if (SongEvents.isCam(e.name) == camTab)
				total++;
		var file = camTab ? "camera.json" : "events.json";
		evInfoTxt.text = (selEv == null ? Lang.tr("Nenhum evento selecionado.", "No event selected.") : "Step " + (Math.round(selEv.step * 100) / 100) + "  ·  " + (ed != null ? ed.label : selEv.name))
			+ "\n" + file + ": " + total;
		EditorTheme.setText(evTypeBtn.ui, selEv == null ? "—" : (ed != null ? ed.label : selEv.name));
		for (i in 0...evRows.length) {
			var f = evFieldOf(i);
			var val = "—";
			if (f != null) {
				var v:Dynamic = selEv.p[i];
				val = f.label + ": " + (v == null ? "—" : f.kind == 3 ? (v == true || v == "true" ? Lang.tr("sim", "yes") : Lang.tr("não", "no")) : Std.string(v));
			}
			EditorTheme.setText(evRows[i].ui, val);
			evRows[i].act = true;
		}
		EditorTheme.setText(slotBtn.ui, "Slot " + selSlot + ": " + slotName(selSlot));
		EditorTheme.setText(charBtn.ui, slots[selSlot].id);
		EditorTheme.setText(posBtn.ui, slots[selSlot].pos != null ? slots[selSlot].pos : "default (" + defaultPoint(selSlot) + ")");
		EditorTheme.setText(dxBtn.ui, selSlot >= 2 ? "X " + slots[selSlot].dx : "—");
		EditorTheme.setText(dyBtn.ui, selSlot >= 2 ? "Y " + slots[selSlot].dy : "—");
		slotSwatch.color = SLOT_COLORS[selSlot % SLOT_COLORS.length] & 0xFFFFFF;
		for (bb in [evTypeBtn, slotBtn, charBtn, posBtn, dxBtn, dyBtn])
			bb.act = true;
		// esconde as linhas que o evento não usa
		if (rightTab == EdTabs.CAMERA || rightTab == EdTabs.EVENTS) {
			var used = ed != null ? ed.fields.length : 0;
			for (i in 0...rowParts.length)
				for (b in rowParts[i])
					b.on = i < used;
			pickBtn.on = camTab;
		}
		for (b in btns)
			paintBtn(b);
	}

	function markDirty():Void {
		dirty = true;
		exitArmed = false;
		mapDirty = true;
		needRedraw = true;
	}
	function snapshot():EdSnap {
		var c:Array<EdNote> = [];
		for (n in notes)
			c.push({step: n.step, lane: n.lane, sus: n.sus, ch: n.ch});
		var ev:Array<EdEvent> = [];
		for (e in events)
			ev.push({step: e.step, name: e.name, p: e.p.copy()});
		var sl:Array<EdSlot> = [];
		for (sx in slots)
			sl.push({id: sx.id, dx: sx.dx, dy: sx.dy, pos: sx.pos});
		return {notes: c, must: must.copy(), events: ev, slots: sl};
	}
	function pushUndo():Void {
		undoS.push(snapshot());
		if (undoS.length > 100)
			undoS.shift();
		redoS = [];
	}
	function restore(s:EdSnap):Void {
		var st = curStep();
		notes = s.notes;
		must = s.must;
		events = s.events;
		slots = s.slots;
		selEv = null;
		selSlot = Std.int(Math.min(selSlot, slots.length - 1));
		rebuildSegs();
		curT = msOfStep(st);
		sel = [];
		refreshHdr();
		markDirty();
	}
	function undo():Void {
		if (undoS.length == 0) {
			setStatus(Lang.tr("Nada pra desfazer.", "Nothing to undo."));
			return;
		}
		redoS.push(snapshot());
		restore(undoS.pop());
		setStatus("Desfeito.");
	}

	function redo():Void {
		if (redoS.length == 0) {
			setStatus(Lang.tr("Nada pra refazer.", "Nothing to redo."));
			return;
		}
		undoS.push(snapshot());
		restore(redoS.pop());
		setStatus("Refeito.");
	}
	function setTime(t:Float):Void {
		curT = Math.max(0, Math.min(songLenMs, t));
		needRedraw = true;
	}
	function navTo(step:Float):Void {
		var was = playing;
		if (was)
			stopPlay();
		scrollVel = 0;
		setTime(msOfStep(step));
		if (was)
			startPlay();
	}
	function navSection(d:Int):Void {
		var cs = curStep() / STEPS;
		var target = d > 0 ? Math.floor(cs + 0.001) + 1 : Math.ceil(cs - 0.001) - 1;
		navTo(Math.max(0, target) * STEPS);
	}

	function setTool(t:Int):Void {
		tool = t;
		setStatus(t == 0 ? Lang.tr("Nota: toque põe/tira nota. Arraste uma nota pra baixo = sustain.", "Note: tap to add/remove. Drag a note down = sustain.") : (t == 1 ? Lang.tr("Seleção: toque numa nota pra marcar/desmarcar.", "Select: tap a note to mark/unmark.") : Lang.tr("Caixa: arraste um retângulo pra selecionar notas.", "Box: drag a rectangle to select notes.")));
	}

	function changeQuant(d:Int):Void {
		quantIdx = (quantIdx + d + QUANTS.length) % QUANTS.length;
		needRedraw = true;
	}

	function setZoom(i:Int):Void {
		zoomIdx = Std.int(Math.max(0, Math.min(ZOOMS.length - 1, i)));
		applyZoom();
	}
	function changeZoom(d:Int):Void
		setZoom(zoomIdx + d);
	function applyVolumes():Void {
		inst.volume = instOn ? 1 : 0;
		if (voices != null)
			voices.volume = voicesOn ? 1 : 0;
	}
	function changeBpm(d:Float):Void {
		if (playing)
			stopPlay();
		var st = curStep();
		bpm = Math.max(20, Math.min(400, bpm + d));
		Conductor.setBpm(bpm);
		rebuildSegs();
		curT = msOfStep(st);
		markDirty();
		setStatus(Lang.tr("BPM mudou: as notas continuam nos mesmos steps (o tempo em ms muda).", "BPM changed: notes stay on the same steps (ms timing changes)."));
	}

	function askNumber(label:String, cur:Float, min:Float, max:Float, apply:Float->Void):Void {
		prompt.open(label, Std.string(cur), function(text) {
			var v = Std.parseFloat(StringTools.replace(text, ",", "."));
			if (Math.isNaN(v))
				setStatus("\"" + text + Lang.tr("\" não é um número.", "\" is not a number."), true);
			else
				apply(Math.max(min, Math.min(max, v)));
		});
	}

	function editName():Void {
		prompt.open(Lang.tr("Nome da música", "Song name"), songName, function(text) {
			if (text == "" || text == songName)
				return;
			songName = text;
			dirty = true;
			exitArmed = false;
		});
	}

	function editBpm():Void
		askNumber("BPM (20 a 400)", bpm, 20, 400, function(v) changeBpm(v - bpm));

	function editSpeed():Void
		askNumber("Scroll speed (0.5 a 6)", speed, 0.5, 6, function(v) {
			speed = v;
			dirty = true;
			exitArmed = false;
		});

	function editStage():Void {
		prompt.open("ID do stage", songObj.stage != null ? Std.string(songObj.stage) : "default", function(text) {
			if (text == "")
				return;
			songObj.stage = text;
			dirty = true;
			exitArmed = false;
		});
	}

	function editChar():Void {
		prompt.open(Lang.tr("ID do personagem", "Character ID"), slots[selSlot].id, function(text) {
			if (EventDefs.charIds().indexOf(text) < 0) {
				setStatus(Lang.tr("Personagem \"", "Character \"") + text + Lang.tr("\" não existe.", "\" does not exist."), true);
				return;
			}
			pushUndo();
			slots[selSlot].id = text;
			markDirty();
			if (selSlot < 2)
				refreshHdr();
		});
	}

	function editOffset(axis:Int):Void {
		if (selSlot < 2)
			return;
		var cur = axis == 0 ? slots[selSlot].dx : slots[selSlot].dy;
		askNumber(axis == 0 ? "Offset X" : "Offset Y", cur, -10000, 10000, function(v) castMove(axis, v - cur));
	}

	function editEvField(field:Int):Void {
		var f = evFieldOf(field);
		if (f == null)
			return;
		var e = selEv;
		var set = function(v:Dynamic) modEvents(function() {
			while (e.p.length <= field)
				e.p.push(EventDefs.get(e.name).fields[e.p.length].def);
			e.p[field] = v;
		});
		var cur:Dynamic = e.p[field] != null ? e.p[field] : f.def;
		switch (f.kind) {
			case 0:
				askNumber(f.label, Std.parseFloat(Std.string(cur)), f.min, f.max, set);
			case 3:
				set(!(cur == true || cur == "true"));
			default:
				prompt.open(f.label, cur == null ? "" : Std.string(cur), function(text) {
					if (f.kind == 1 && f.opts != null && f.opts.indexOf(text) < 0)
						setStatus("Opções: " + f.opts.join(", "), true);
					else
						set(text);
				});
		}
	}

	function nextDiff():Void {
		if (dirty) {
			setStatus(Lang.tr("Salve antes de trocar de dificuldade.", "Save before changing difficulty."), true);
			return;
		}
		var diffs = Song.difficulties(songId);
		diff = diffs[(diffs.indexOf(diff) + 1) % diffs.length];
		inst.stop();
		if (voices != null)
			voices.stop();
		FlxG.resetState();
	}

	function changeSpeed(d:Float):Void {
		speed = Math.max(0.5, Math.min(6, Math.round((speed + d) * 10) / 10));
		dirty = true;
		exitArmed = false;
	}
	function toggleFocusHere():Void {
		toggleFocus(curSection());
	}

	function toggleFocus(sec:Int):Void {
		pushUndo();
		ensureSection(sec);
		must[sec] = !must[sec];
		markDirty();
		setStatus(Lang.tr("Câmera da seção ", "Camera of section ") + (sec + 1) + ": " + (must[sec] ? Lang.tr("jogador", "player") : Lang.tr("oponente", "opponent")) + Lang.tr(" (as notas não mudam de lado).", " (notes don't change sides)."));
	}
	function inSection(n:EdNote, sec:Int):Bool
		return n.step >= sec * STEPS - 0.01 && n.step < (sec + 1) * STEPS - 0.01;

	function clearSection():Void {
		var sec = curSection();
		pushUndo();
		var keep:Array<EdNote> = [];
		for (n in notes)
			if (!inSection(n, sec))
				keep.push(n);
		notes = keep;
		sel = [];
		markDirty();
		setStatus(Lang.tr("Seção ", "Section ") + (sec + 1) + Lang.tr(" limpa.", " cleared."));
	}

	function copyPrev():Void {
		var sec = curSection();
		if (sec == 0) {
			setStatus(Lang.tr("Não tem seção anterior.", "There is no previous section."));
			return;
		}
		pushUndo();
		var keep:Array<EdNote> = [];
		var added:Array<EdNote> = [];
		for (n in notes) {
			if (inSection(n, sec))
				continue;
			keep.push(n);
			if (inSection(n, sec - 1))
				added.push({step: n.step + STEPS, lane: n.lane, sus: n.sus, ch: n.ch});
		}
		notes = keep.concat(added);
		ensureSection(sec);
		must[sec] = must[sec - 1];
		sel = [];
		markDirty();
		setStatus(Lang.tr("Copiado da seção anterior.", "Copied from the previous section."));
	}

	function noteAtTap(lane:Int, rawStep:Float):EdNote {
		var target = snapFloor(rawStep);
		var best:EdNote = null;
		var bd = 1e9;
		for (n in notes)
			if (n.lane == lane) {
				if (Math.abs(n.step - target) < 0.01)
					return n;
				if (!onSnap(n.step) && rawStep >= n.step && rawStep < n.step + 1) {
					var d = rawStep - n.step;
					if (d < bd) {
						best = n;
						bd = d;
					}
				}
			}
		return best;
	}
	function toggleNoteAt(lane:Int, rawStep:Float):Void {
		var ex = noteAtTap(lane, rawStep);
		pushUndo();
		if (ex != null) {
			notes.remove(ex);
			sel.remove(ex);
		} else {
			var st = snapFloor(rawStep);
			if (st < 0) {
				undoS.pop();
				return;
			}
			notes.push({step: st, lane: lane, sus: 0, ch: -1});
			if (hitOn)
				playSnd(hitSnd, 0.3);
		}
		markDirty();
	}

	function placeAtPlayhead(lane:Int):Void
		toggleNoteAt(lane, snapRound(curStep()));
	function selectSection():Void {
		var sec = curSection();
		sel = [];
		for (n in notes)
			if (inSection(n, sec))
				sel.push(n);
		needRedraw = true;
		setStatus(sel.length + Lang.tr(" notas selecionadas (seção ", " notes selected (section ") + (sec + 1) + ").");
	}

	function copySel():Void {
		if (sel.length == 0) {
			setStatus("Nada selecionado.");
			return;
		}
		var m = 1e9;
		for (n in sel)
			m = Math.min(m, n.step);
		clip = [];
		for (n in sel)
			clip.push({d: n.step - m, lane: n.lane, sus: n.sus, ch: n.ch});
		setStatus(clip.length + Lang.tr(" notas copiadas. Role até o destino e toque em Colar.", " notes copied. Scroll to the target and tap Paste."));
	}
	function pasteSel():Void {
		if (clip.length == 0) {
			setStatus("Área de cópia vazia.");
			return;
		}
		pushUndo();
		var base = snapRound(curStep());
		sel = [];
		for (c in clip) {
			var n:EdNote = {step: base + c.d, lane: c.lane, sus: c.sus, ch: c.ch};
			notes.push(n);
			sel.push(n);
		}
		markDirty();
		setStatus(clip.length + Lang.tr(" notas coladas no step ", " notes pasted at step ") + Math.round(base) + ".");
	}

	function deleteSel():Void {
		if (sel.length == 0) {
			setStatus("Nada selecionado.");
			return;
		}
		pushUndo();
		for (n in sel)
			notes.remove(n);
		setStatus(sel.length + Lang.tr(" notas apagadas.", " notes deleted."));
		sel = [];
		markDirty();
	}

	function moveSel(dStep:Float, dLane:Int):Void {
		if (sel.length == 0) {
			setStatus(Lang.tr("Selecione notas primeiro (ferramenta Seleção ou Caixa).", "Select notes first (Select or Box tool)."));
			return;
		}
		for (n in sel)
			if (n.step + dStep < -0.001 || n.lane + dLane < 0 || n.lane + dLane > 7) {
				setStatus(Lang.tr("Não dá pra mover mais nessa direção.", "Can't move further that way."));
				return;
			}
		pushUndo();
		for (n in sel) {
			n.step += dStep;
			n.lane += dLane;
		}
		markDirty();
	}

	function readPointer():Void {
		pJust = false;
		pUp = false;
		if (activeId == -99) {
			pHeld = false;
			for (t in FlxG.touches.list)
				if (t.justPressed) {
					activeId = t.touchPointID;
					px = t.screenX;
					py = t.screenY;
					pJust = true;
					pHeld = true;
					return;
				}
			#if !mobile
			if (FlxG.mouse.justPressed) {
				activeId = -1;
				px = FlxG.mouse.screenX;
				py = FlxG.mouse.screenY;
				pJust = true;
				pHeld = true;
			}
			#end
			return;
		}
		var found = false;
		for (t in FlxG.touches.list)
			if (t.touchPointID == activeId) {
				found = true;
				px = t.screenX;
				py = t.screenY;
				if (t.justReleased)
					pUp = true;
				break;
			}
		#if !mobile
		if (activeId == -1) {
			found = true;
			px = FlxG.mouse.screenX;
			py = FlxG.mouse.screenY;
			if (FlxG.mouse.justReleased)
				pUp = true;
		}
		#end
		if (!found)
			pUp = true;
		if (pUp) {
			pHeld = false;
			activeId = -99;
		}
	}
	function inGrid(x:Float, y:Float):Bool
		return x >= gx - CAMW && x < stripX(1) + EVW + 2 && y >= GY0 && y < GY0 + GH;

	function btnHit(b:EdBtn, x:Float, y:Float):Bool
		return b.on && (b.en == null || b.en()) && x >= b.x && x <= b.x + b.w && y >= b.y && y <= b.y + b.h;
	function seekTo(y:Float):Void {
		setTime((y - GY0) / GH * songLenMs);
		scrollVel = 0;
	}
	function handlePointer(elapsed:Float):Void {
		readPointer();
		if (pJust) {
			gKind = 0;
			pressedBtn = null;
			for (b in btns)
				if (btnHit(b, px, py)) {
					pressedBtn = b;
					gKind = 1;
					break;
				}
			if (menuOpen >= 0) {
				if (pressedBtn == null) {
					setMenu(-1);
					gKind = 9;
				} else if (pressedBtn.tab < 100 && menuHeads.indexOf(pressedBtn) < 0)
					setMenu(-1);
			}
			if (gKind == 0 && px >= SEEK_X && py >= GY0 && py < GY0 + GH) {
				gKind = 2;
				seekResume = playing;
				if (playing)
					stopPlay();
			} else if (gKind == 0 && inGrid(px, py)) {
				gKind = 3;
				gSX = px;
				gSY = py;
				gSCurT = curT;
				gMode = 0;
				scrollVel = 0;
				gNote = null;
				if (px >= gx && px < gx + 8 * cw && tool == 0)
					gNote = noteAtTap(Std.int(Math.max(0, Math.min(7, Math.floor((px - gx) / cw)))), stepOfY(py));
			}
		}
		if (gKind == 1) {
			if (pUp) {
				var b = pressedBtn;
				pressedBtn = null;
				gKind = 0;
				if (b != null && btnHit(b, px, py))
					b.cb();
			}
		} else if (gKind == 2) {
			if (pHeld || pUp)
				seekTo(py);
			if (pUp) {
				gKind = 0;
				if (seekResume)
					startPlay();
			}
		} else if (gKind == 3)
			gridGesture(elapsed);
	}
	function gridGesture(elapsed:Float):Void {
		var dx = px - gSX;
		var dy = py - gSY;
		if (gMode == 0 && (pHeld || pUp) && dx * dx + dy * dy > 144) {
			if (tool == 0 && gNote != null && dy > 0 #if !mobile && !FlxG.keys.pressed.SHIFT #end) {
				gMode = 2;
				pushUndo();
			} else if (tool == 2 #if !mobile || FlxG.keys.pressed.SHIFT #end)
				gMode = 3;
			else {
				gMode = 1;
				if (playing)
					stopPlay();
			}
		}
		if (gMode == 1) {
			var old = curT;
			setTime(msOfStep(stepOfMs(gSCurT) - dy / stepH()));
			if (elapsed > 0)
				scrollVel = scrollVel * 0.6 + 0.4 * ((curT - old) / elapsed);
		} else if (gMode == 2) {

			var len = stepOfY(py) - 0.5 - gNote.step;
			gNote.sus = len < snapStep() * 0.5 ? 0 : Math.max(snapStep(), snapRound(len));
			needRedraw = true;
			dirty = true;
			mapDirty = false;
			setStatus("Sustain: " + (Math.round(gNote.sus * 100) / 100) + " steps");
		} else if (gMode == 3) {
			var x0 = Math.min(gSX, px);
			var y0 = Math.min(gSY, py);
			boxSpr.visible = true;
			boxSpr.setGraphicSize(Math.max(1, Math.abs(dx)), Math.max(1, Math.abs(dy)));
			boxSpr.updateHitbox();
			boxSpr.setPosition(x0, y0);
		}
		if (pUp) {
			var m = gMode;
			gKind = 0;
			gMode = 0;
			if (m == 0)
				tapGrid(px, py);
			else if (m == 2) {
				markDirty();
				gNote = null;
			} else if (m == 3) {
				boxSpr.visible = false;
				applyBox(Math.min(gSX, px), Math.min(gSY, py), Math.max(gSX, px), Math.max(gSY, py));
			}
		}
	}
	function applyBox(x0:Float, y0:Float, x1:Float, y1:Float):Void {
		sel = [];
		for (n in notes) {
			var cx = gx + n.lane * cw + cw / 2;
			var cy = yOfStep(n.step) + cw / 2;
			if (cx >= x0 && cx <= x1 && cy >= y0 && cy <= y1)
				sel.push(n);
		}
		needRedraw = true;
		setStatus(sel.length + Lang.tr(" notas selecionadas.", " notes selected."));
	}
	function tapGrid(x:Float, y:Float):Void {
		var rawStep = stepOfY(y);
		if (x >= gx + 8 * cw) {
			tapEvents(y, x >= stripX(1) - 1 ? 1 : 0);
			return;
		}
		if (x < gx) {
			if (rawStep >= 0)
				toggleFocus(Std.int(Math.floor(rawStep / STEPS)));
			return;
		}
		var lane = Std.int(Math.max(0, Math.min(7, Math.floor((x - gx) / cw))));
		if (tool == 0 #if !mobile && !FlxG.keys.pressed.SHIFT #end)
			toggleNoteAt(lane, rawStep);
		else {
			var n = noteAtTap(lane, rawStep);
			if (n == null)
				sel = [];
			else if (sel.indexOf(n) >= 0)
				sel.remove(n);
			else
				sel.push(n);
			needRedraw = true;
		}
	}
	function getEvText():FlxText {
		var t:FlxText;
		if (evTextN >= evTexts.length) {
			t = new FlxText(0, 0, EVW, "", 10);
			t.setFormat(EditorTheme.font, EditorTheme.fontSize(10), 0xFFFFFFFF, FlxTextAlign.CENTER);
			t.antialiasing = false;
			evTxtGrp.add(t);
			evTexts.push(t);
		} else
			t = evTexts[evTextN];
		evTextN++;
		t.visible = true;
		return t;
	}

	function refreshHdr():Void {
		for (i in 0...2) {
			var old = hdrIcons[i];
			var ic = new HealthIcon(charIcon(slots[i].id), false);
			ic.setGraphicSize(32, 32);
			ic.updateHitbox();
			var idx = members.indexOf(old);
			remove(old, true);
			insert(idx < 0 ? members.length : idx, ic);
			old.destroy();
			hdrIcons[i] = ic;
		}
		applyZoom();
	}

	function triRow(y:Float, tab:Int, f:Void->Void, g:Void->Void, ?en:Void->Bool):EdBtn {
		var l = mk(RX, y, 28, 28, "‹", f, 0, 17, tab);
		var c = mk(RX + 32, y, RW - 64, 28, "", function() {}, 4, 13, tab);
		var r = mk(RX + RW - 28, y, 28, 28, "›", g, 0, 17, tab);
		if (en != null) {
			enableWhen(l, en);
			enableWhen(r, en);
		}
		return c;
	}

	function evRow(y:Float, field:Int):EdBtn {
		var w = 34.0;
		var en = function() return evFieldOf(field) != null;
		var a = enableWhen(mk(RX, y, w, 28, "‹‹", function() evStepField(field, -1, true), 0, 15, 2), en);
		var b = enableWhen(mk(RX + w + 4, y, w, 28, "‹", function() evStepField(field, -1, false), 0, 15, 2), en);
		var c = mk(RX + 2 * (w + 4), y, RW - 4 * (w + 4), 28, "", function() editEvField(field), 4, 13, 2);
		var d = enableWhen(mk(RX + RW - 2 * w - 4, y, w, 28, "›", function() evStepField(field, 1, false), 0, 15, 2), en);
		var e = enableWhen(mk(RX + RW - w, y, w, 28, "››", function() evStepField(field, 1, true), 0, 15, 2), en);
		rowParts.push([a, b, c, d, e]);
		return c;
	}

	function evFieldOf(field:Int):EvField {
		if (selEv == null)
			return null;
		var d = EventDefs.get(selEv.name);
		return d == null || field >= d.fields.length ? null : d.fields[field];
	}

	function stripX(strip:Int):Float
		return gx + 8 * cw + 3 + strip * (EVW + 2);

	function modEvents(f:Void->Void):Void {
		var st = curStep();
		pushUndo();
		f();
		sortEvents();
		rebuildSegs();
		curT = msOfStep(st);
		markDirty();
	}

	function addEventAt(step:Float, camera:Bool):Void {
		var d = EventDefs.get(camera ? lastCamType : lastEvType);
		var e:EdEvent = {step: Math.max(0, step), name: d.name, p: EventDefs.defaults(d)};
		modEvents(function() {
			events.push(e);
		});
		selEv = e;
		setRightTab(camera ? EdTabs.CAMERA : EdTabs.EVENTS);
		setStatus(Lang.tr("Evento \"", "Event \"") + d.label + Lang.tr("\" criado no passo ", "\" created at step ") + (Math.round(e.step * 100) / 100) + ".");
	}

	function deleteEv():Void {
		if (selEv == null)
			return;
		var e = selEv;
		modEvents(function() {
			events.remove(e);
		});
		selEv = null;
		setStatus(Lang.tr("Evento apagado.", "Event deleted."));
	}

	function evCycleType(dir:Int):Void {
		if (selEv == null)
			return;
		var cam = SongEvents.isCam(selEv.name);
		var L = EventDefs.LIST.filter(function(d) return d.camera == cam);
		var i = 0;
		for (k in 0...L.length)
			if (L[k].name == selEv.name)
				i = k;
		var d = L[(i + dir + L.length) % L.length];
		var e = selEv;
		modEvents(function() {
			e.name = d.name;
			e.p = EventDefs.defaults(d);
		});
		if (cam)
			lastCamType = d.name;
		else
			lastEvType = d.name;
	}

	function evStepField(field:Int, dir:Int, big:Bool):Void {
		var f = evFieldOf(field);
		if (f == null)
			return;
		var e = selEv;
		modEvents(function() {
			while (e.p.length < field)
				e.p.push(EventDefs.get(e.name).fields[e.p.length].def);
			e.p[field] = EventDefs.stepVal(f, e.p[field], dir, big);
		});
	}

	function canPick():Bool
		return selEv != null && (selEv.name == "Camera Position" || selEv.name == "Camera Movement");

	// abre o palco pra arrastar a câmera com o dedo
	function pickCamera():Void {
		if (!canPick())
			return;
		if (playing)
			stopPlay();
		var e = selEv;
		var move = e.name == "Camera Movement";
		var zoom:Null<Float> = null;
		for (z in events) {
			if (z.step > e.step + 0.001)
				break;
			if (z.name == "Camera Zoom" && z.p[2] != "camHUD" && z.p[6] != "stage" && z.p[7] != true)
				zoom = SongEvents.num(z.p[1], 0.9);
		}
		var slot = move ? Std.int(SongEvents.num(e.p[0], 1)) : -1;
		var x = SongEvents.num(e.p[move ? 5 : 0], 0);
		var y = SongEvents.num(e.p[move ? 6 : 1], 0);
		var stage = songObj.stage != null ? Std.string(songObj.stage) : "default";
		persistentUpdate = false;
		openSubState(new CameraPickSubState(stage, slots, slot, x, y, move || e.p[6] == true, zoom, function(nx:Float, ny:Float) {
			modEvents(function() {
				while (e.p.length < 7)
					e.p.push(EventDefs.get(e.name).fields[e.p.length].def);
				e.p[move ? 5 : 0] = nx;
				e.p[move ? 6 : 1] = ny;
				if (!move)
					e.p[6] = false;
			});
		}));
	}

	function evMove(dir:Int):Void {
		if (selEv == null)
			return;
		var e = selEv;
		var ns = e.step + dir * snapStep();
		if (ns < 0)
			return;
		modEvents(function() {
			e.step = ns;
		});
	}

	function evNav(dir:Int):Void {
		if (events.length == 0) {
			setStatus(Lang.tr("Ainda não há eventos.", "No events yet."));
			return;
		}
		var cs = curStep();
		var camTab = rightTab == EdTabs.CAMERA;
		var list = events.filter(function(e) return SongEvents.isCam(e.name) == camTab);
		var tgt:EdEvent = null;
		var ci = selEv != null ? list.indexOf(selEv) : -1;
		if (ci >= 0) {
			var i = ci + dir;
			if (i >= 0 && i < list.length)
				tgt = list[i];
		} else
			for (e in list) {
				if (dir > 0 && e.step > cs + 0.01) {
					tgt = e;
					break;
				}
				if (dir < 0 && e.step < cs - 0.01)
					tgt = e;
			}
		if (tgt == null) {
			setStatus(Lang.tr("Não há mais eventos nessa direção.", "No more events that way."));
			return;
		}
		selEv = tgt;
		navTo(tgt.step);
	}

	function tapEvents(y:Float, strip:Int):Void {
		var ebh = Math.max(14, Math.min(cw - 4, 24));
		var hits:Array<EdEvent> = [];
		var stacks:Map<Int, Int> = new Map();
		for (e in events) {
			if (SongEvents.isCam(e.name) != (strip == 0))
				continue;
			var ek = Math.round(e.step * 100);
			var kk = stacks.exists(ek) ? stacks.get(ek) : 0;
			stacks.set(ek, kk + 1);
			var by = yOfStep(e.step) + kk * (ebh + 1);
			if (y >= by - 2 && y <= by + ebh + 2)
				hits.push(e);
		}
		if (hits.length > 0) {
			selEv = hits[(hits.indexOf(selEv) + 1) % hits.length];
			setRightTab(strip == 0 ? EdTabs.CAMERA : EdTabs.EVENTS);
			return;
		}
		addEventAt(snapFloor(stepOfY(y)), strip == 0);
	}

	function slotName(i:Int):String
		return i == 0 ? "Oponente" : (i == 1 ? "Jogador" : "Slot " + (i + 1));

	function castStepSlot(d:Int):Void
		selSlot = (selSlot + d + slots.length) % slots.length;

	function castStepChar(d:Int):Void {
		var ids = EventDefs.charIds();
		if (ids.length == 0)
			return;
		pushUndo();
		var i = ids.indexOf(slots[selSlot].id);
		i = i < 0 ? 0 : (i + d + ids.length) % ids.length;
		slots[selSlot].id = ids[i];
		markDirty();
		if (selSlot < 2)
			refreshHdr();
		setStatus(slotName(selSlot) + " agora é \"" + ids[i] + "\".");
	}

	function defaultPoint(i:Int):String
		return i == 0 ? "dad" : (i == 1 ? "bf" : "gf");

	// alterna: padrao -> dad -> bf -> gf (so grava no chart quando nao e o padrao)
	function castStepPos(d:Int):Void {
		var opts:Array<String> = [null, "dad", "bf", "gf"];
		var i = opts.indexOf(slots[selSlot].pos);
		i = (i < 0 ? 0 : i + d + opts.length) % opts.length;
		pushUndo();
		slots[selSlot].pos = opts[i];
		markDirty();
	}

	function castMove(axis:Int, d:Float):Void {
		if (selSlot < 2)
			return;
		pushUndo();
		if (axis == 0)
			slots[selSlot].dx += d;
		else
			slots[selSlot].dy += d;
		markDirty();
	}

	function castAdd():Void {
		if (slots.length >= 8)
			return;
		pushUndo();
		var n = slots.length - 2;
		var ids = EventDefs.charIds();
		var dx:Float = n == 0 ? 0 : (n % 2 == 1 ? 1 : -1) * 170 * Math.ceil(n / 2);
		slots.push({id: ids.indexOf("bf") >= 0 ? "bf" : (ids.length > 0 ? ids[0] : "bf"), dx: dx, dy: 0});
		selSlot = slots.length - 1;
		markDirty();
		setStatus(Lang.tr("Slot adicionado. Troque o personagem e atribua notas a ele.", "Slot added. Change the character and assign notes to it."));
	}

	function castRemove():Void {
		if (selSlot < 2)
			return;
		pushUndo();
		var r = selSlot;
		slots.splice(r, 1);
		for (n in notes) {
			if (n.ch == r)
				n.ch = -1;
			else if (n.ch > r)
				n.ch--;
		}
		for (e in events)
			if (e.name == "Camera Focus" || e.name == "Camera Movement" || e.name == "Change Character" || e.name == "Play Anim") {
				var v = SongEvents.num(e.p[0], -1);
				if (Std.int(v) == r)
					e.p[0] = e.name == "Camera Focus" ? -1 : 1;
				else if (v > r)
					e.p[0] = Std.int(v) - 1;
			}
		selSlot = Std.int(Math.min(selSlot, slots.length - 1));
		markDirty();
	}

	function notesInSection(sec:Int):Array<EdNote> {
		var a:Array<EdNote> = [];
		for (n in notes)
			if (inSection(n, sec))
				a.push(n);
		return a;
	}

	function assignNotes(list:Array<EdNote>, ch:Int):Void {
		if (list.length == 0) {
			setStatus(Lang.tr("Nenhuma nota para atribuir.", "No notes to assign."));
			return;
		}
		pushUndo();
		for (n in list)
			n.ch = ch;
		markDirty();
		setStatus(list.length + Lang.tr(" notas -> ", " notes -> ") + (ch < 0 ? Lang.tr("cantor padrão do lado", "side's default singer") : slotName(ch)) + ".");
	}

	function togglePlay():Void {
		if (playing)
			stopPlay();
		else
			startPlay();
	}
	function startPlay():Void {
		if (curT >= songLenMs - 100) {
			setStatus(Lang.tr("Fim da música: volte ao início ou role pra trás.", "End of song: go to the start or scroll back."));
			return;
		}
		applyVolumes();
		inst.play(true, curT);
		if (voices != null)
			voices.play(true, curT);
		lastT = curT;
		playing = true;
		scrollVel = 0;
	}

	function stopPlay():Void {
		inst.pause();
		if (voices != null)
			voices.pause();
		playing = false;
		needRedraw = true;
	}

	function updatePlayback():Void {
		var t = inst.time;
		if (t < lastT)
			lastT = t;
		var hit = false;
		for (n in notes) {
			var nt = msOfStep(n.step);
			if (nt > lastT && nt <= t) {
				hit = true;
				var s = strums[n.lane];
				s.play("confirm");
				s.resetTimer = 0.12;
			}
		}
		if (hit && hitOn)
			playSnd(hitSnd, 0.35);
		if (metroOn && Math.floor(stepOfMs(t) / 4) != Math.floor(stepOfMs(lastT) / 4))
			playSnd(metroSnd, 0.5);
		lastT = t;
		curT = Math.min(t, songLenMs);
		needRedraw = true;
		if (!inst.playing)
			stopPlay();
	}

	function save():Bool {
		#if sys
		var mod = Paths.currentMod();
		if (mod == "" || !Paths.externalReady) {
			setStatus(Lang.tr("Escolha um MOD antes de salvar (menu principal: deslize pra esquerda). A base não é alterada.", "Choose a MOD before saving (main menu: swipe left). Base files are not changed."), true);
			return false;
		}
		try {
			var lastSec = 0;
			for (n in notes)
				lastSec = Std.int(Math.max(lastSec, Math.floor((n.step + 0.001) / STEPS)));
			for (e in extras)
				lastSec = Std.int(Math.max(lastSec, Math.floor((e.step + 0.001) / STEPS)));
			var count = Std.int(Math.max(lastSec + 1, must.length));
			ensureSection(count - 1);

			var secs:Array<Dynamic> = [];
			var sns:Array<Array<Dynamic>> = [];
			for (i in 0...count) {
				var sn:Array<Dynamic> = [];
				sns.push(sn);
				secs.push({mustHitSection: must[i], sectionNotes: sn});
			}
			for (n in notes) {
				var si = Std.int(Math.floor((n.step + 0.001) / STEPS));
				var t = Math.round(msOfStep(n.step) * 100) / 100;
				var sus = n.sus > 0 ? Math.round((msOfStep(n.step + n.sus) - msOfStep(n.step)) * 100) / 100 : 0;
				var isPlayer = n.lane >= 4;
				var d = n.lane % 4;
				var fileLane = (isPlayer == must[si]) ? d : d + 4;
				if (n.ch >= 0)
					sns[si].push([t, fileLane, sus, n.ch]);
				else
					sns[si].push([t, fileLane, sus]);
			}
			for (e in extras)
			{
				var ea:Array<Dynamic> = e.arr.copy();
				ea[0] = Math.round(msOfStep(e.step) * 100) / 100;
				sns[Std.int(Math.floor((e.step + 0.001) / STEPS))].push(ea);
			}
			for (sn in sns)
				sn.sort(function(a:Dynamic, b:Dynamic) return a[0] < b[0] ? -1 : (a[0] > b[0] ? 1 : 0));

			var out:Dynamic = {};
			for (f in Reflect.fields(songObj))
				Reflect.setField(out, f, Reflect.field(songObj, f));
			Reflect.setField(out, "song", songName);
			Reflect.setField(out, "bpm", bpm);
			Reflect.setField(out, "speed", speed);
			Reflect.setField(out, "notes", secs);
			Reflect.setField(out, "player2", slots[0].id);
			Reflect.setField(out, "player1", slots[1].id);
			if (slots[0].pos != null)
				Reflect.setField(out, "player2Pos", slots[0].pos);
			else
				Reflect.deleteField(out, "player2Pos");
			if (slots[1].pos != null)
				Reflect.setField(out, "player1Pos", slots[1].pos);
			else
				Reflect.deleteField(out, "player1Pos");
			var exs:Array<Dynamic> = [];
			for (i in 2...slots.length) {
				var ex:Dynamic = {id: slots[i].id, dx: slots[i].dx, dy: slots[i].dy};
				if (slots[i].pos != null)
					Reflect.setField(ex, "pos", slots[i].pos);
				exs.push(ex);
			}
			Reflect.setField(out, "chars", exs);
			Reflect.deleteField(out, "events"); // agora ficam em arquivos separados

			var dir = Paths.modsDir() + mod + "/songs/" + songId + "/";
			if (!Paths.ensureDir(dir))
				throw "could not create " + dir;
			var camOut:Array<Dynamic> = [];
			var evOut:Array<Dynamic> = [];
			for (ev in events) {
				var t = Math.round(msOfStep(ev.step) * 100) / 100;
				if (SongEvents.isCam(ev.name))
					camOut.push({name: ev.name, time: t, params: ev.p});
				else
					evOut.push({t: t, e: ev.name, v1: ev.p[0] == null ? "" : Std.string(ev.p[0]), v2: ev.p[1] == null ? "" : Std.string(ev.p[1])});
			}
			File.saveContent(dir + "camera.json", Json.stringify({events: camOut}, null, " "));
			File.saveContent(dir + "events.json", Json.stringify({events: evOut}, null, " "));
			var file = "chart.json";
			if (Song.isNew(songId)) {
				dir += "charts/";
				if (!Paths.ensureDir(dir))
					throw "could not create " + dir;
				file = diff + ".json";
				var meta:Dynamic = Song.meta(songId);
				if (meta != null) {
					meta.name = songName;
					File.saveContent(Paths.modsDir() + mod + "/songs/" + songId + "/meta.json", Json.stringify(meta, null, " "));
				}
				Reflect.deleteField(out, "song");
				File.saveContent(dir + file, Json.stringify(out));
			} else
				File.saveContent(dir + file, Json.stringify({song: out}));
			addToSongList(mod);
			dirty = false;
			isNew = false;
			setStatus(Lang.tr("Salvo! ", "Saved! ") + notes.length + Lang.tr(" notas em ", " notes in ") + dir + file);
			return true;
		} catch (e:Dynamic) {
			setStatus(Lang.tr("ERRO ao salvar: ", "ERROR while saving: ") + Std.string(e), true);
			return false;
		}
		#else
		return false;
		#end
	}

	#if sys
	function addToSongList(mod:String):Void {
		var list:Array<Dynamic> = Paths.json("data/songlist.json");
		if (list == null)
			list = [];
		var found = false;
		for (i in 0...list.length) {
			var e:Dynamic = list[i];
			if ((Std.isOfType(e, String) ? e : e.id) != songId)
				continue;
			found = true;
			if (Std.isOfType(e, String))
				list[i] = {id: songId, name: songName, icon: "face"};
			else
				e.name = songName;
		}
		if (!found)
			list.push({id: songId, name: songName, icon: "face"});
		var dir = Paths.modsDir() + mod + "/data/";
		if (!Paths.ensureDir(dir))
			return;
		File.saveContent(dir + "songlist.json", Json.stringify(list, null, " "));
	}
	#end

	function testSong():Void {
		if (playing)
			stopPlay();
		if (!save())
			return;
		inst.stop();
		if (voices != null)
			voices.stop();
		PlayState.songId = songId;
		PlayState.difficulty = diff;
		TransitionSubState.go(new PlayState());
	}
	function leave():Void {
		if (dirty && !exitArmed) {
			exitArmed = true;
			setStatus(Lang.tr("ALTERAÇÕES NÃO SALVAS! Toque em voltar (←) de novo pra sair sem salvar.", "UNSAVED CHANGES! Tap back (←) again to leave without saving."), true);
			return;
		}
		inst.stop();
		if (voices != null)
			voices.stop();
		TransitionSubState.go(new ChartPickState());
	}

	#if !mobile
	function mouseLane():Int {
		var x = FlxG.mouse.screenX;
		var y = FlxG.mouse.screenY;
		if (x < gx || x >= gx + 8 * cw || y < GY0 || y >= GY0 + GH)
			return -1;
		return Std.int(Math.max(0, Math.min(7, Math.floor((x - gx) / cw))));
	}

	function sustainAtMouse(d:Int):Void {
		var lane = mouseLane();
		if (lane < 0)
			return;
		var n = noteAtTap(lane, stepOfY(FlxG.mouse.screenY));
		if (n == null)
			return;
		pushUndo();
		n.sus = Math.max(0, n.sus + d * snapStep());
		markDirty();
		setStatus("Sustain: " + (Math.round(n.sus * 100) / 100) + " steps");
	}

	// botao direito apaga (segurando, apaga varias) e o fantasma mostra onde a nota vai cair
	function updateMouse():Void {
		var lane = mouseLane();
		if (FlxG.mouse.justReleasedRight)
			erasing = false;
		if (lane >= 0 && FlxG.mouse.pressedRight && gKind == 0) {
			var n = noteAtTap(lane, stepOfY(FlxG.mouse.screenY));
			if (n != null) {
				if (!erasing)
					pushUndo();
				erasing = true;
				notes.remove(n);
				sel.remove(n);
				markDirty();
			}
		}
		var st = lane >= 0 ? snapFloor(stepOfY(FlxG.mouse.screenY)) : -1.0;
		ghost.visible = lane >= 0 && st >= 0 && gKind == 0 && !playing;
		if (ghost.visible) {
			ghost.setGraphicSize(cw - 4, cw - 4);
			ghost.updateHitbox();
			ghost.setPosition(gx + lane * cw + 2, yOfStep(st) + 2);
		}
	}
	#end

	function handleKeys():Void {
		var k = FlxG.keys;
		if (k.justPressed.SPACE)
			togglePlay();
		if (k.justPressed.RIGHT)
			navSection(1);
		if (k.justPressed.LEFT)
			navSection(-1);
		if (k.justPressed.DOWN) {
			if (playing)
				stopPlay();
			setTime(msOfStep(curStep() + snapStep()));
		}
		if (k.justPressed.UP) {
			if (playing)
				stopPlay();
			setTime(msOfStep(curStep() - snapStep()));
		}
		if (k.justPressed.DELETE)
			deleteSel();
		if (k.justPressed.N)
			addEventAt(snapRound(curStep()), rightTab != EdTabs.EVENTS);
		if (k.pressed.CONTROL) {
			if (k.justPressed.Z) {
				if (k.pressed.SHIFT)
					redo();
				else
					undo();
			}
			if (k.justPressed.Y)
				redo();
			if (k.justPressed.S)
				save();
			if (k.justPressed.C)
				copySel();
			if (k.justPressed.V)
				pasteSel();
		}
		for (i in 0...8)
			if (FlxG.keys.anyJustPressed([NUM_KEYS[i]]))
				placeAtPlayhead(i);
		#if !mobile
		if (k.justPressed.Q)
			sustainAtMouse(-1);
		if (k.justPressed.E)
			sustainAtMouse(1);
		if (FlxG.mouse.wheel != 0 && k.pressed.CONTROL)
			changeZoom(FlxG.mouse.wheel > 0 ? 1 : -1);
		else if (FlxG.mouse.wheel != 0) {
			if (playing)
				stopPlay();
			setTime(msOfStep(curStep() - FlxG.mouse.wheel * snapStep() * 2));
		}
		#end
	}

	override function update(elapsed:Float):Void {
		Controls.update();
		super.update(elapsed);
		if (prompt.isOpen) {
			if (playing)
				stopPlay();
			if (Controls.back)
				prompt.back();
			readPointer();
			prompt.handle(pJust, px, py);
			scrollVel = 0;
			gKind = 0;
			pressedBtn = null;
			updateHud();
			return;
		}
		if (Controls.back) {
			leave();
			return;
		}
		handleKeys();
		handlePointer(elapsed);
		#if !mobile
		updateMouse();
		#end
		if (playing)
			updatePlayback();
		else if (!(gKind == 3 && gMode == 1) && Math.abs(scrollVel) > 30) {
			setTime(curT + scrollVel * elapsed);
			scrollVel *= Math.exp(-5 * elapsed);
			if (curT <= 0 || curT >= songLenMs)
				scrollVel = 0;
		} else if (!(gKind == 3 && gMode == 1))
			scrollVel = 0;
		if (mapDirty && !(gKind == 3 && gMode == 2))
			rebuildMap();
		if (needRedraw)
			redraw();
		updateHud();
	}
}

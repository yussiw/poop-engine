package states.editors;

import backend.CharData;
import backend.Conductor;
import backend.Controls;
import backend.EventDefs;
import backend.Options;
import backend.Paths;
import backend.Song;
import objects.Character;
import objects.HealthIcon;
import objects.Note;
import objects.Strum;
import states.PlayState;
import states.TransitionSubState;
import flixel.FlxG;
import haxe.ui.components.Button;
import ui.EditorTheme;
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
typedef EdEvent = {step:Float, name:String, v1:String, v2:String, ?params:Array<Dynamic>};
typedef EdSlot = {id:String, dx:Float, dy:Float};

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
	public static inline var NOTE:Int = 5;
	public static inline var CHARTING:Int = 6;
	public static inline var CAMERA:Int = 4;
	public static final ORDER:Array<Int> = [6, 3, 4, 2, 5, 1, 0];
	public static final NAMES:Array<String> = ["Charting", "Cast", "Camera", "Events", "Note", "Section", "Song"];
}
typedef EdPool = {arr:Array<FlxSprite>, grp:FlxTypedGroup<FlxSprite>, n:Int};
typedef EdSnap = {notes:Array<EdNote>, must:Array<Bool>, events:Array<EdEvent>, slots:Array<EdSlot>};
typedef EdExtra = {step:Float, arr:Array<Dynamic>};
typedef EdClip = {d:Float, lane:Int, sus:Float, ch:Int};
class ChartEditorState extends FlxState {
	public static var songId:String = "demo";
	public static var isNew:Bool = false;
	public static var newName:String = "Nova Musica";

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
	static inline var EVW:Int = 34;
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
	static var lastEvType:String = "Camera Zoom";
	static final ZOOMS:Array<Float> = [0.75, 1.0, 1.25, 1.5];
	static final NUM_KEYS:Array<FlxKey> = [FlxKey.ONE, FlxKey.TWO, FlxKey.THREE, FlxKey.FOUR, FlxKey.FIVE, FlxKey.SIX, FlxKey.SEVEN, FlxKey.EIGHT];

	var songObj:Dynamic;
	var songName:String = "";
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
	var evL1:FlxText;
	var evL2:FlxText;
	var evTypeBtn:EdBtn;
	var evV1:EdBtn;
	var evV2:EdBtn;
	var camEaseBtn:EdBtn;
	var camDirBtn:EdBtn;
	var slotBtn:EdBtn;
	var charBtn:EdBtn;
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
	var bgPool:EdPool;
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
	var bpmTxt:FlxText;
	var speedTxt:FlxText;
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

		bgPool = mkPool();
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
		applyZoom();
		rebuildMap();
		setTime(0);
		var mod = Paths.currentMod();
		var dir = (mod == "" ? "<seu mod>" : mod) + "/songs/" + songId + "/";
		if (!hasInst)
			setStatus("Sem Inst.ogg: usando a música do menu (102 BPM) só pra testar. Ponha Inst.ogg (e Voices.ogg) em mods/" + dir);
		else
			setStatus("Pronto. Toque na grade pra pôr/tirar notas, arraste no vazio pra rolar.");
	}

	function loadChart():Void {
		var raw:Dynamic = isNew ? null : (Song.isNew(songId) ? Song.chart(songId, diff) : Paths.json('songs/$songId/chart.json'));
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
			{id: songObj.player2 != null ? Std.string(songObj.player2) : "dad", dx: 0, dy: 0},
			{id: songObj.player1 != null ? Std.string(songObj.player1) : "bf", dx: 0, dy: 0}
		];
		var exl:Array<Dynamic> = songObj.chars != null ? songObj.chars : [];
		for (c in exl) {
			var cdx:Float = c.dx != null ? c.dx : 0;
			var cdy:Float = c.dy != null ? c.dy : 0;
			slots.push({id: Std.string(c.id), dx: cdx, dy: cdy});
		}
		selSlot = 0;
		selEv = null;

		var rawEv:Array<Dynamic> = songObj.events != null ? songObj.events : [];
		var sideEvents:Dynamic = Paths.json('songs/$songId/events.json');
		if (sideEvents != null && sideEvents.events != null)
			rawEv = sideEvents.events;
		var sideCamera:Dynamic = Paths.json('songs/$songId/camera.json');
		if (sideCamera != null && sideCamera.events != null) {
			if (sideEvents == null || sideEvents.events == null)
				rawEv = rawEv.filter(function(e:Dynamic) return !isCameraEventName(Std.string(e.e)));
			for (ce in (cast sideCamera.events:Array<Dynamic>)) {
				var cname = ce.name != null ? Std.string(ce.name) : Std.string(ce.e);
				var ct:Float = ce.time != null ? ce.time : ce.t;
				var cv1 = ce.v1 != null ? Std.string(ce.v1) : "";
				var cv2 = ce.v2 != null ? Std.string(ce.v2) : "";
				if (ce.params != null) {
					var cp:Array<Dynamic> = ce.params;
					if (cname == "Camera Movement") { cv1 = Std.string(cp[0]); cv2 = Std.string(cp[2]); }
					else if (cname == "Camera Position") { cv1 = Std.string(cp[0]); cv2 = Std.string(cp[1]); }
					else if (cname == "Camera Zoom" && cp.length > 3) { cv1 = Std.string(cp[1]); cv2 = Std.string(cp[3]); }
					else if (cname == "Camera Flash" && cp.length > 2) { cv1 = Std.string(cp[1]); cv2 = Std.string(cp[2]); }
				}
				rawEv.push({t: ct, e: cname, v1: cv1, v2: cv2, params: ce.params});
			}
		}
		var bs:Array<Dynamic> = rawEv.filter(function(e:Dynamic) return Std.string(e.e) == "Change BPM");
		bs.sort(function(a:Dynamic, b:Dynamic) return a.t < b.t ? -1 : (a.t > b.t ? 1 : 0));
		segS = [0];
		segMs = [0];
		segB = [bpm];
		for (e in bs) {
			var nb = Std.parseFloat(Std.string(e.v1));
			if (Math.isNaN(nb) || nb <= 0)
				continue;
			var et:Float = e.t;
			var i = segS.length - 1;
			if (et <= segMs[i])
				segB[i] = nb;
			else {
				segS.push(segS[i] + (et - segMs[i]) * segB[i] / 15000);
				segMs.push(et);
				segB.push(nb);
			}
		}
		events = [];
		for (e in rawEv) {
			var et2:Float = e.t;
			events.push({step: stepOfMs(et2), name: Std.string(e.e), v1: e.v1 != null ? Std.string(e.v1) : "", v2: e.v2 != null ? Std.string(e.v2) : "", params: e.params});
		}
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
		events.sort(function(a:EdEvent, b:EdEvent) return a.step < b.step ? -1 : (a.step > b.step ? 1 : 0));

	function rebuildSegs():Void {
		segS = [0];
		segMs = [0];
		segB = [bpm];
		var bs = events.filter(function(e:EdEvent) return e.name == "Change BPM");
		bs.sort(function(a:EdEvent, b:EdEvent) return a.step < b.step ? -1 : (a.step > b.step ? 1 : 0));
		for (e in bs) {
			var nb = Std.parseFloat(e.v1);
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
			t.setFormat(flixel.system.FlxAssets.FONT_DEFAULT, EditorTheme.fontSize(11), C_TEXT, FlxTextAlign.CENTER);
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
	function redraw():Void {
		needRedraw = false;
		var sh = stepH();
		var cs = curStep();
		var topStep = cs - (PH - GY0) / sh;
		var botStep = cs + (GY0 + GH - PH) / sh;
		var gw = 8 * cw;
		poolBegin(bgPool);
		var r0 = Math.floor(topStep);
		var r1 = Math.ceil(botStep);
		var curSecNow = curSection();
		for (r in r0...(r1 + 1)) {
			var ry = yOfStep(r);
			var inCur = Math.floor(r / STEPS) == curSecNow;
			for (c in 0...8) {
				var odd = ((r + c) % 2) == 0;
				var col:Int = r < 0 ? 0xFF1A1A1A : (inCur ? (odd ? 0xFFDFDFDF : 0xFFBFBFBF) : (odd ? 0xFF5F5F5F : 0xFF4A4A4A));
				poolRect(bgPool, gx + c * cw, ry, cw, sh, col);
			}
		}
		poolEnd(bgPool);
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
		var exx = gx + 8 * cw + 4;
		var stacks:Map<Int, Int> = new Map();
		for (ev in events) {
			var ek = Math.round(ev.step * 100);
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
		t.setFormat(flixel.system.FlxAssets.FONT_DEFAULT, EditorTheme.fontSize(size), color, align);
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
			var tb = mk(RX - 12 + i * 52, 68, 50, 24, EdTabs.NAMES[i], function() setRightTab(tid), 3);
			tb.ui.customStyle.fontSize = EditorTheme.uiFontSize(12);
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

		// aba SONG
		header(RX, 104, RW, "BPM:", EdTabs.SONG);
		bpmTxt = label(RX, 122, 120, 18, C_TEXT, FlxTextAlign.LEFT, EdTabs.SONG);
		var bd = [-10, -1, 1, 10];
		var bl = ["−10", "−1", "+1", "+10"];
		var bw = (RW - 18) / 4;
		for (i in 0...4) {
			var v = bd[i];
			mk(RX + i * (bw + 6), 148, bw, 28, bl[i], function() changeBpm(v), 0, 13, EdTabs.SONG);
		}
		header(RX, 192, RW, "Scroll speed:", EdTabs.SONG);
		speedTxt = label(RX, 210, 120, 18, C_TEXT, FlxTextAlign.LEFT, EdTabs.SONG);
		mk(RX, 236, hw, 28, "−", function() changeSpeed(-0.1), 0, 13, EdTabs.SONG);
		mk(RX + hw + 6, 236, hw, 28, "+", function() changeSpeed(0.1), 0, 13, EdTabs.SONG);
		if (hasDiff) {
			header(RX, 280, RW, "Difficulty:", EdTabs.SONG);
			mk(RX, 298, RW, 28, diff.toUpperCase() + "  ▸", nextDiff, 0, 13, EdTabs.SONG);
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

		// Aba Camera: o editor de eventos é compartilhado, mas a seleção é separada por tipo.
		label(RX, 414, RW, 11, C_MUTED, FlxTextAlign.LEFT, EdTabs.CAMERA).text = "EASING";
		camEaseBtn = triRow(430, EdTabs.CAMERA, function() cycleCamEase(-1), function() cycleCamEase(1), function() return selEv != null && selEv.name == "Camera Movement");
		label(RX, 462, RW, 11, C_MUTED, FlxTextAlign.LEFT, EdTabs.CAMERA).text = "DIRECTION";
		camDirBtn = triRow(478, EdTabs.CAMERA, function() cycleCamDir(-1), function() cycleCamDir(1), function() return selEv != null && selEv.name == "Camera Movement");
		// abas EVENTS e CAST (conteudo original)
		evInfoTxt = label(RX, 104, RW, 12, C_TEXT, FlxTextAlign.LEFT, 2);
		var hasEv = function() return selEv != null;
		mk(RX, 142, 64, 28, "‹ Ev.", function() evNav(-1), 0, 13, 2);
		mk(RX + 70, 142, 112, 28, "+ Add", function() {
			lastEvType = rightTab == EdTabs.CAMERA ? "Camera Movement" : "Change BPM";
			addEventAt(snapRound(curStep()));
		}, 1, 14, 2);
		mk(RX + 188, 142, 64, 28, "Ev. ›", function() evNav(1), 0, 13, 2);
		label(RX, 178, RW, 11, C_MUTED, FlxTextAlign.LEFT, 2).text = "TYPE";
		evTypeBtn = triRow(194, 2, function() evCycleType(-1), function() evCycleType(1), hasEv);
		evL1 = label(RX, 230, RW, 11, C_MUTED, FlxTextAlign.LEFT, 2);
		evV1 = evRow(246, 1);
		evL2 = label(RX, 282, RW, 11, C_MUTED, FlxTextAlign.LEFT, 2);
		evV2 = evRow(298, 2);
		var half2 = (RW - 8) / 2;
		enableWhen(mk(RX, 334, half2, 28, "Move ↑", function() evMove(-1), 0, 14, 2), hasEv);
		enableWhen(mk(RX + half2 + 8, 334, half2, 28, "Move ↓", function() evMove(1), 0, 14, 2), hasEv);
		enableWhen(mk(RX, 368, RW, 28, "Delete event", deleteEv, 2, 15, 2), hasEv);
		label(RX, 406, RW, 11, C_MUTED, FlxTextAlign.LEFT, 2).text = "Click the right strip of the grid to select or create an event.";

		label(RX, 104, RW, 11, C_MUTED, FlxTextAlign.LEFT, 3).text = "SLOT (color = note corner mark)";
		slotSwatch = panel(RX + RW - 20, 103, 20, 12, 0xFFFFFFFF);
		slotBtn = triRow(120, 3, function() castStepSlot(-1), function() castStepSlot(1));
		label(RX, 156, RW, 11, C_MUTED, FlxTextAlign.LEFT, 3).text = "SLOT CHARACTER";
		charBtn = triRow(172, 3, function() castStepChar(-1), function() castStepChar(1));
		var isExtra = function() return selSlot >= 2;
		label(RX, 208, RW, 11, C_MUTED, FlxTextAlign.LEFT, 3).text = "X / Y POSITION (extras only)";
		dxBtn = triRow(224, 3, function() castMove(0, -20), function() castMove(0, 20), isExtra);
		dyBtn = triRow(256, 3, function() castMove(1, -20), function() castMove(1, 20), isExtra);
		enableWhen(mk(RX, 292, RW, 28, "+ Add character", castAdd, 1, 14, 3), function() return slots.length < 8);
		enableWhen(mk(RX, 324, RW, 28, "Remove slot", castRemove, 2, 14, 3), isExtra);
		label(RX, 362, RW, 11, C_MUTED, FlxTextAlign.LEFT, 3).text = "WHO SINGS THE NOTES";
		enableWhen(mk(RX, 378, RW, 28, "Assign to selection", function() assignNotes(sel, selSlot), 0, 13, 3), function() return sel.length > 0);
		mk(RX, 410, RW, 28, "Assign to section", function() assignNotes(notesInSection(curSection()), selSlot), 0, 13, 3);
		enableWhen(mk(RX, 442, RW, 28, "Reset selection", function() assignNotes(sel, -1), 0, 13, 3), function() return sel.length > 0);
		label(RX, 478, RW, 11, C_MUTED, FlxTextAlign.LEFT, 3).text = "Unassigned notes use the side's Player/Opponent.";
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
		if (i == EdTabs.CAMERA || i == EdTabs.EVENTS) {
			for (b in btns)
				if ((b.tab == EdTabs.CAMERA || b.tab == EdTabs.EVENTS) && b.y < 410)
					b.tab = i;
			for (t in tabTexts)
				if ((t.tab == EdTabs.CAMERA || t.tab == EdTabs.EVENTS) && t.t.y < 410)
					t.tab = i;
		}
		for (b in btns)
			if (b.tab >= 0 && b.tab < 100)
				b.on = b.tab == i;
		for (t in tabTexts)
			t.t.visible = t.tab == i;
		if (slotSwatch != null)
			slotSwatch.visible = i == EdTabs.CAST;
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
		modTxt.text = (mod == "" ? "No mod (cannot save)" : "Mod: " + mod) + "  ·  " + songId;
		timeTxt.text = fmtTime(curT) + " / " + fmtTime(songLenMs);
		infoTxt.text = "Step  " + Math.floor(curStep()) + "\nBeat  " + Math.floor(curStep() / 4) + "\nSection  " + (sec + 1) + "\nBPM  " + (Math.round(bpm * 100) / 100) + "\nNotes  " + notes.length
			+ (sel.length > 0 ? "\nSelected  " + sel.length : "");
		bpmTxt.text = Std.string(Math.round(bpm * 100) / 100);
		speedTxt.text = Std.string(Math.round(speed * 10) / 10);
		snapBtn.ui.text = "Snap 1/" + QUANTS[quantIdx];
		zoomBtn.ui.text = "Zoom " + Math.round(ZOOMS[zoomIdx] * 100) + "%";
		focusBtn.ui.text = "Camera: " + (mustAt(sec) ? "Player" : "Opponent");
		playBtn.ui.text = playing ? "Pause" : "Play";
		metroBtn.ui.text = onOff(metroOn, "Metronome");
		hitBtn.ui.text = onOff(hitOn, "Note sounds");
		voicesBtn.ui.text = onOff(voicesOn, "Voices");
		instBtn.ui.text = onOff(instOn, "Instrumental");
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
		var ef1 = ed != null ? ed.f1 : null;
		var ef2 = ed != null ? ed.f2 : null;
		evInfoTxt.text = selEv == null ? "No event selected.\nTotal: " + events.length : "Step " + (Math.round(selEv.step * 100) / 100) + "  ·  " + (ed != null ? ed.label : selEv.name) + "\nTotal: " + events.length;
		evTypeBtn.ui.text = ed != null ? ed.label : "—";
		evL1.text = ef1 != null ? ef1.label : "";
		evL2.text = ef2 != null ? ef2.label : "";
		evV1.ui.text = ef1 != null ? selEv.v1 : "—";
		evV2.ui.text = ef2 != null ? selEv.v2 : "—";
		slotBtn.ui.text = "Slot " + selSlot + ": " + slotName(selSlot);
		charBtn.ui.text = slots[selSlot].id;
		dxBtn.ui.text = selSlot >= 2 ? "X " + slots[selSlot].dx : "—";
		dyBtn.ui.text = selSlot >= 2 ? "Y " + slots[selSlot].dy : "—";
		slotSwatch.color = SLOT_COLORS[selSlot % SLOT_COLORS.length] & 0xFFFFFF;
		for (bb in [evTypeBtn, evV1, evV2, slotBtn, charBtn, dxBtn, dyBtn])
			bb.act = true;
		if (camEaseBtn != null) camEaseBtn.ui.text = selectedCamParam(3, "quart");
		if (camDirBtn != null) camDirBtn.ui.text = selectedCamParam(4, "Out");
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
			ev.push({step: e.step, name: e.name, v1: e.v1, v2: e.v2, params: e.params == null ? null : e.params.copy()});
		var sl:Array<EdSlot> = [];
		for (sx in slots)
			sl.push({id: sx.id, dx: sx.dx, dy: sx.dy});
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
			setStatus("Nada pra desfazer.");
			return;
		}
		redoS.push(snapshot());
		restore(undoS.pop());
		setStatus("Desfeito.");
	}

	function redo():Void {
		if (redoS.length == 0) {
			setStatus("Nada pra refazer.");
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
		setStatus(t == 0 ? "Nota: toque põe/tira nota. Arraste uma nota pra baixo = sustain." : (t == 1 ? "Seleção: toque numa nota pra marcar/desmarcar." : "Caixa: arraste um retângulo pra selecionar notas."));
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
		setStatus("BPM mudou: as notas continuam nos mesmos steps (o tempo em ms muda).");
	}

	function nextDiff():Void {
		if (dirty) {
			setStatus("Salve antes de trocar de dificuldade.", true);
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
		setStatus("Câmera da seção " + (sec + 1) + ": " + (must[sec] ? "jogador" : "oponente") + " (as notas não mudam de lado).");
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
		setStatus("Seção " + (sec + 1) + " limpa.");
	}

	function copyPrev():Void {
		var sec = curSection();
		if (sec == 0) {
			setStatus("Não tem seção anterior.");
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
		setStatus("Copiado da seção anterior.");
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
		setStatus(sel.length + " notas selecionadas (seção " + (sec + 1) + ").");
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
		setStatus(clip.length + " notas copiadas. Role até o destino e toque em Colar.");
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
		setStatus(clip.length + " notas coladas no step " + Math.round(base) + ".");
	}

	function deleteSel():Void {
		if (sel.length == 0) {
			setStatus("Nada selecionado.");
			return;
		}
		pushUndo();
		for (n in sel)
			notes.remove(n);
		setStatus(sel.length + " notas apagadas.");
		sel = [];
		markDirty();
	}

	function moveSel(dStep:Float, dLane:Int):Void {
		if (sel.length == 0) {
			setStatus("Selecione notas primeiro (ferramenta Seleção ou Caixa).");
			return;
		}
		for (n in sel)
			if (n.step + dStep < -0.001 || n.lane + dLane < 0 || n.lane + dLane > 7) {
				setStatus("Não dá pra mover mais nessa direção.");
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
		return x >= gx - CAMW && x < gx + 8 * cw + EVW + 8 && y >= GY0 && y < GY0 + GH;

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
		setStatus(sel.length + " notas selecionadas.");
	}
	function tapGrid(x:Float, y:Float):Void {
		var rawStep = stepOfY(y);
		if (x >= gx + 8 * cw) {
			tapEvents(y);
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
	function isCameraEventName(name:String):Bool
		return StringTools.startsWith(name, "Camera ") || name == "Zoom Bump";

	function getEvText():FlxText {
		var t:FlxText;
		if (evTextN >= evTexts.length) {
			t = new FlxText(0, 0, EVW, "", 10);
			t.setFormat(flixel.system.FlxAssets.FONT_DEFAULT, EditorTheme.fontSize(10), 0xFFFFFFFF, FlxTextAlign.CENTER);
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
		var w = 38.0;
		var en = function() return evFieldOf(field) != null;
		enableWhen(mk(RX, y, w, 28, "‹‹", function() evStepField(field, -1, true), 0, 15, 2), en);
		enableWhen(mk(RX + w + 4, y, w, 28, "‹", function() evStepField(field, -1, false), 0, 15, 2), en);
		var c = mk(RX + 2 * (w + 4), y, RW - 4 * (w + 4), 28, "", function() {}, 4, 13, 2);
		enableWhen(mk(RX + RW - 2 * w - 4, y, w, 28, "›", function() evStepField(field, 1, false), 0, 15, 2), en);
		enableWhen(mk(RX + RW - w, y, w, 28, "››", function() evStepField(field, 1, true), 0, 15, 2), en);
		return c;
	}

	function evFieldOf(field:Int):EvField {
		if (selEv == null)
			return null;
		var d = EventDefs.get(selEv.name);
		return d == null ? null : (field == 1 ? d.f1 : d.f2);
	}

	function modEvents(f:Void->Void):Void {
		var st = curStep();
		pushUndo();
		f();
		sortEvents();
		rebuildSegs();
		curT = msOfStep(st);
		markDirty();
	}

	function addEventAt(step:Float):Void {
		var d = EventDefs.get(lastEvType);
		if (d == null)
			d = EventDefs.LIST[0];
		var e:EdEvent = {step: Math.max(0, step), name: d.name, v1: d.f1 != null ? d.f1.def : "", v2: d.f2 != null ? d.f2.def : ""};
		if (e.name == "Camera Movement") e.params = [0, true, 4, "quart", "Out", 0, 0];
		if (e.name == "Camera Position") e.params = [500, 300, true, 4, "quart", "Out", false];
		modEvents(function() {
			events.push(e);
		});
		selEv = e;
		setRightTab(isCameraEventName(e.name) ? EdTabs.CAMERA : EdTabs.EVENTS);
		setStatus("Evento \"" + d.label + "\" criado no passo " + (Math.round(e.step * 100) / 100) + ".");
	}

	function deleteEv():Void {
		if (selEv == null)
			return;
		var e = selEv;
		modEvents(function() {
			events.remove(e);
		});
		selEv = null;
		setStatus("Evento apagado.");
	}

	function evCycleType(dir:Int):Void {
		if (selEv == null)
			return;
		var L = EventDefs.LIST.filter(function(d) return isCameraEventName(d.name) == (rightTab == EdTabs.CAMERA));
		if (L.length == 0) return;
		var i = 0;
		for (k in 0...L.length)
			if (L[k].name == selEv.name)
				i = k;
		var d = L[(i + dir + L.length) % L.length];
		var e = selEv;
		modEvents(function() {
			e.name = d.name;
			e.v1 = d.f1 != null ? d.f1.def : "";
			e.v2 = d.f2 != null ? d.f2.def : "";
			e.params = d.name == "Camera Movement" ? [0, true, 4, "quart", "Out", 0, 0] : (d.name == "Camera Position" ? [500, 300, true, 4, "quart", "Out", false] : null);
		});
		lastEvType = d.name;
	}

	function selectedCamParam(index:Int, fallback:String):String
		return selEv != null && selEv.params != null && selEv.params.length > index ? Std.string(selEv.params[index]) : fallback;

	function cycleCamEase(dir:Int):Void {
		if (selEv == null || selEv.name != "Camera Movement") return;
		var values = ["linear", "quad", "cube", "quart", "quint", "sine", "elastic"];
		var i = values.indexOf(selectedCamParam(3, "quart"));
		if (i < 0) i = 3;
		pushUndo();
		if (selEv.params == null) selEv.params = [Std.parseFloat(selEv.v1), true, Std.parseFloat(selEv.v2), "quart", "Out", 0, 0];
		selEv.params[3] = values[(i + dir + values.length) % values.length];
		markDirty();
	}

	function cycleCamDir(dir:Int):Void {
		if (selEv == null || selEv.name != "Camera Movement") return;
		var values = ["In", "Out", "InOut"];
		var i = values.indexOf(selectedCamParam(4, "Out"));
		if (i < 0) i = 1;
		pushUndo();
		if (selEv.params == null) selEv.params = [Std.parseFloat(selEv.v1), true, Std.parseFloat(selEv.v2), "quart", "Out", 0, 0];
		selEv.params[4] = values[(i + dir + values.length) % values.length];
		markDirty();
	}

	function evStepField(field:Int, dir:Int, big:Bool):Void {
		var f = evFieldOf(field);
		if (f == null)
			return;
		var e = selEv;
		modEvents(function() {
			if (field == 1)
				e.v1 = EventDefs.stepVal(f, e.v1, dir, big);
			else
				e.v2 = EventDefs.stepVal(f, e.v2, dir, big);
		});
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
			setStatus("Ainda não há eventos.");
			return;
		}
		var cs = curStep();
		var tgt:EdEvent = null;
		var ci = selEv != null ? events.indexOf(selEv) : -1;
		if (ci >= 0) {
			var i = ci + dir;
			if (i >= 0 && i < events.length)
				tgt = events[i];
		} else
			for (e in events) {
				if (dir > 0 && e.step > cs + 0.01) {
					tgt = e;
					break;
				}
				if (dir < 0 && e.step < cs - 0.01)
					tgt = e;
			}
		if (tgt == null) {
			setStatus("Não há mais eventos nessa direção.");
			return;
		}
		selEv = tgt;
		navTo(tgt.step);
	}

	function tapEvents(y:Float):Void {
		var ebh = Math.max(14, Math.min(cw - 4, 24));
		var hits:Array<EdEvent> = [];
		var stacks:Map<Int, Int> = new Map();
		for (e in events) {
			var ek = Math.round(e.step * 100);
			var kk = stacks.exists(ek) ? stacks.get(ek) : 0;
			stacks.set(ek, kk + 1);
			var by = yOfStep(e.step) + kk * (ebh + 1);
			if (y >= by - 2 && y <= by + ebh + 2)
				hits.push(e);
		}
		if (hits.length > 0) {
			selEv = hits[(hits.indexOf(selEv) + 1) % hits.length];
			setRightTab(isCameraEventName(selEv.name) ? EdTabs.CAMERA : EdTabs.EVENTS);
			needRedraw = true;
			return;
		}
		lastEvType = rightTab == EdTabs.CAMERA ? "Camera Movement" : "Change BPM";
		addEventAt(snapFloor(stepOfY(y)));
	}

	function slotName(i:Int):String
		return i == 0 ? "Oponente" : (i == 1 ? "Jogador" : "Extra " + (i - 1));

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
		setStatus("Personagem extra adicionado. Troque o personagem e atribua notas a ele.");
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
			if (e.name == "Camera Focus" || e.name == "Change Character" || e.name == "Play Anim") {
				var v = Std.parseFloat(e.v1);
				if (Math.isNaN(v))
					continue;
				if (Std.int(v) == r)
					e.v1 = e.name == "Camera Focus" ? "-1" : "1";
				else if (v > r)
					e.v1 = Std.string(Std.int(v) - 1);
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
			setStatus("Nenhuma nota para atribuir.");
			return;
		}
		pushUndo();
		for (n in list)
			n.ch = ch;
		markDirty();
		setStatus(list.length + " notas -> " + (ch < 0 ? "cantor padrão do lado" : slotName(ch)) + ".");
	}

	function togglePlay():Void {
		if (playing)
			stopPlay();
		else
			startPlay();
	}
	function startPlay():Void {
		if (curT >= songLenMs - 100) {
			setStatus("Fim da música: volte ao início ou role pra trás.");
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
			setStatus("Escolha um MOD antes de salvar (menu principal: deslize pra esquerda). A base não é alterada.", true);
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
			var exs:Array<Dynamic> = [];
			for (i in 2...slots.length)
				exs.push({id: slots[i].id, dx: slots[i].dx, dy: slots[i].dy});
			Reflect.setField(out, "chars", exs);
			var evo:Array<Dynamic> = [];
			var cam:Array<Dynamic> = [];
			for (ev in events) {
				var t = Math.round(msOfStep(ev.step) * 100) / 100;
				if (isCameraEventName(ev.name)) {
					if (ev.name == "Camera Movement") {
						var p:Array<Dynamic> = ev.params != null ? ev.params.copy() : [0, true, 4, "quart", "Out", 0, 0];
						p[0] = Std.parseFloat(ev.v1); p[2] = Std.parseFloat(ev.v2);
						cam.push({time: t, name: ev.name, params: p});
					} else if (ev.name == "Camera Position") {
						var p:Array<Dynamic> = ev.params != null ? ev.params.copy() : [500, 300, true, 4, "quart", "Out", false];
						p[0] = Std.parseFloat(ev.v1); p[1] = Std.parseFloat(ev.v2);
						cam.push({time: t, name: ev.name, params: p});
					}
					else if (ev.name == "Camera Zoom" && ev.params != null) {
						var p:Array<Dynamic> = ev.params.copy();
						p[1] = Std.parseFloat(ev.v1); p[3] = Std.parseFloat(ev.v2);
						cam.push({time: t, name: ev.name, params: p});
					} else if (ev.name == "Camera Flash" && ev.params != null) {
						var p:Array<Dynamic> = ev.params.copy();
						p[1] = ev.v1; p[2] = Std.parseFloat(ev.v2);
						cam.push({time: t, name: ev.name, params: p});
					} else if (ev.name == "Camera Zoom" || ev.name == "Camera Focus" || ev.name == "Camera Shake" || ev.name == "Camera Flash" || ev.name == "Zoom Bump")
						cam.push({t: t, e: ev.name, v1: ev.v1, v2: ev.v2});
				} else
					evo.push({t: t, e: ev.name, v1: ev.v1, v2: ev.v2});
			}
			Reflect.deleteField(out, "events");

			var dir = Paths.modsDir() + mod + "/songs/" + songId + "/";
			if (!Paths.ensureDir(dir))
				throw "não consegui criar " + dir;
			File.saveContent(dir + "events.json", Json.stringify({events: evo}, null, " "));
			File.saveContent(dir + "camera.json", Json.stringify({events: cam}, null, " "));
			var file = "chart.json";
			if (Song.isNew(songId)) {
				dir += "charts/";
				if (!Paths.ensureDir(dir))
					throw "não consegui criar " + dir;
				file = diff + ".json";
				Reflect.deleteField(out, "song");
				File.saveContent(dir + file, Json.stringify(out));
			} else
				File.saveContent(dir + file, Json.stringify({song: out}));
			addToSongList(mod);
			dirty = false;
			isNew = false;
			setStatus("Salvo! " + notes.length + " notas em " + dir + file);
			return true;
		} catch (e:Dynamic) {
			setStatus("ERRO ao salvar: " + Std.string(e), true);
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
		for (e in list)
			if ((Std.isOfType(e, String) ? e : e.id) == songId)
				return;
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
			setStatus("ALTERAÇÕES NÃO SALVAS! Toque em voltar (←) de novo pra sair sem salvar.", true);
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
			addEventAt(snapRound(curStep()));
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

package;

import backend.CrashHandler;
import backend.FpsInfo;
import backend.Options;
import backend.Paths;
import backend.Shaders;
import ui.TouchCursor;

import flixel.FlxG;
import flixel.FlxGame;
import openfl.display.Sprite;
import states.TitleState;

class Main extends Sprite {
	static var instance:Main;
	static var fpsDisplay:FpsInfo;

	public function new() {
		super();
		instance = this;
		CrashHandler.init();
		trace("[Main] iniciando FlxGame");
		addChild(new FlxGame(1280, 720, TitleState, 60, 60, true, false));
		trace("[Main] FlxGame ok");
		states.TransitionSubState.init();
		Shaders.init();
		FlxG.autoPause = false;
		#if android
		// sem isso o Lime manda o app pra segundo plano ao soltar o botao voltar,
		// mesmo que o state ja tenha tratado o Controls.back
		FlxG.android.preventDefaultKeys = [flixel.input.android.FlxAndroidKey.BACK];
		#end
		FlxG.save.bind("poopengine");
		trace("[Main] save ok");
		Paths.init();
		trace("[Main] Paths.init ok");
		scripting.AddonScripts.init();
		Options.load();
		trace("[Main] Options.load ok");
		TouchCursor.init();
		trace("[Main] TouchCursor.init ok");
		FlxG.signals.postStateSwitch.add(function() trace("[Main] estado: " + Type.getClassName(Type.getClass(FlxG.state))));
		#if !mobile
		FlxG.mouse.visible = true;
		#else
		FlxG.mouse.visible = false;
		#end
	}

	public static function setFpsVisible(v:Bool):Void {
		if (instance == null)
			return;
		if (fpsDisplay == null) {
			if (!v)
				return;
			fpsDisplay = new FpsInfo(10, 3, 0xFFFFFF);
			instance.addChild(fpsDisplay);
		}
		fpsDisplay.visible = v;
	}
}

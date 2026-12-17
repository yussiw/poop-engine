package scripting;

import backend.StateRedirect;
import flixel.FlxG;
import states.MainMenuState;
import states.ModState;
import states.OptionsState;
import states.PlayState;
import states.TitleState;

// Leva os scripts dos add-ons para os states que nao carregam scripts sozinhos
// (freeplay, story mode, creditos, selecao de mods...). Editores ficam de fora.
class AddonScripts {
	static var current:StateScript;
	static var hooked:Bool = false;

	public static function init():Void {
		if (hooked)
			return;
		hooked = true;
		FlxG.signals.postStateSwitch.add(attach);
		FlxG.signals.preStateSwitch.add(detach);
		FlxG.signals.preUpdate.add(function() {
			if (current != null)
				current.call("onUpdate", [FlxG.elapsed]);
		});
		FlxG.signals.postUpdate.add(function() {
			if (current != null)
				current.call("onUpdatePost", [FlxG.elapsed]);
		});
	}

	static function attach():Void {
		current = null;
		var s:Dynamic = FlxG.state;
		// esses ja rodam os scripts dos add-ons por conta propria
		if (Std.isOfType(s, TitleState) || Std.isOfType(s, MainMenuState) || Std.isOfType(s, OptionsState)
			|| Std.isOfType(s, ModState) || Std.isOfType(s, PlayState))
			return;
		var cls = Type.getClassName(Type.getClass(s));
		if (cls.indexOf("states.editors.") == 0)
			return;
		current = new StateScript(s, StateRedirect.norm(cls), null, true);
		current.call("onCreate");
		current.call("onCreatePost");
	}

	static function detach():Void {
		if (current != null)
			current.call("onDestroy");
		current = null;
	}
}

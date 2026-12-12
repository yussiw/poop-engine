package scripting;

import flixel.FlxSprite;
import polymod.hscript.HScriptedClass;

/**
 * Generic FlxSprite base for Polymod HScript classes (.hxc).
 * Script classes can extend FlxSprite and be created with
 * ScriptedFlxSprite.scriptInit("ClassName", x, y).
 */
@:keep
@:hscriptClass
class ScriptedFlxSprite extends FlxSprite implements HScriptedClass
{
}

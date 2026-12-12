package scripting;

import objects.Character;

import polymod.hscript.HScriptedClass;

/**
 * Base class for characters implemented as Polymod HScript classes (.hxc).
 *
 * A scripted character class extends Character and is instantiated through
 * ScriptedCharacter.scriptInit(className, x, y, characterId, isPlayer).
 */
@:keep
@:hscriptClass
class ScriptedCharacter extends Character implements HScriptedClass
{
}

# Haxe Script Classes (.hxc)

Poop Engine uses the Polymod HScript class system used by the original Friday Night Funkin' (V-Slice).

## Location

Place scripts inside the active mod. Example:

```
mods/MyMod/
  _polymod_meta.json
  data/scripts/characters/bf.hxc
```

The mod needs a valid `_polymod_meta.json`, including valid Semantic Version values for `api_version` and `mod_version`. Classes are loaded when the active mod is selected and reloaded when it changes.

## Scripted characters

A class extending `Character` is used automatically when its class name matches the character ID:

```haxe
import Character;

class bf extends Character
{
    public function new(x:Float, y:Float, id:String, isPlayer:Bool)
    {
        super(x, y, id, isPlayer);
    }

    override public function dance():Void
    {
        super.dance();
        // Character-specific behavior.
    }
}
```

Save it as `data/scripts/characters/bf.hxc`. When a chart requests the character ID `bf`, the scripted class is instantiated.

If the class name differs from the character ID, set `scriptClass` in the character JSON:

```json
{
  "scriptClass": "characters.CustomBF"
}
```

## Generic scripted sprites

Classes extending `FlxSprite` can be registered through `ScriptedFlxSprite` and instantiated with `ScriptedFlxSprite.scriptInit("ClassName", x, y)`.

## Compatibility

- `.hxc` files are parsed as scripted classes.
- Existing `.hx` event scripts continue using Poop Engine's original script loader.
- Polymod is explicitly configured to scan only `.hxc`, so it does not reinterpret existing `.hx` scripts.

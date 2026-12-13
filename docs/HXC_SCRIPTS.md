# Haxe Script Classes (.hxc)

Poop Engine supports scripted classes through Polymod's HScript class system. These files use the `.hxc` extension and are different from the engine's legacy `.hx` event scripts.

## Requirements

- Put the script inside the currently selected mod.
- The mod must contain a valid `_polymod_meta.json`.
- The script must use the `.hxc` extension.
- Scripted character classes must extend `scripting.ScriptedCharacter`, **not `Character` directly**.

The distinction in the last point is important: `ScriptedCharacter` extends the engine's `Character` class and implements Polymod's `HScriptedClass` interface. That interface is what allows Polymod to discover and register the scripted class. A class that extends `Character` directly may parse as HScript, but it will not be registered as a scripted character class.

## Script location

For a mod named `MyMod`, use this structure:

```text
mods/
  MyMod/
    _polymod_meta.json
    data/
      scripts/
        characters/
          bfniku.hxc
    data/
      characters/
        bfniku.json
```

The character JSON and the script are separate files:

- `data/characters/bfniku.json` defines the character's image, animations, offsets, and other character data.
- `data/scripts/characters/bfniku.hxc` contains the custom HScript class.

Select the mod in the Mod Select menu. Poop Engine loads its `.hxc` classes when the active mod is initialized or changed.

## Scripted characters

A scripted character must extend `ScriptedCharacter`. Import it using its full package path:

```haxe
import scripting.ScriptedCharacter;

class bfniku extends ScriptedCharacter
{
    public function new(x:Float, y:Float, id:String, isPlayer:Bool)
    {
        super(x, y, id, isPlayer);
        color = 0xFF88FF88;
    }

    override public function dance():Void
    {
        super.dance();
        angle = angle == 5 ? -5 : 5;
    }
}
```

Save this example as:

```text
data/scripts/characters/bfniku.hxc
```

When the game creates a character with the ID `bfniku`, `Character.create()` checks the registered scripted character classes. If a registered class matches the requested class name, it creates that scripted class instead of the normal `Character`.

**Important:** the engine's character creation path must use `Character.create(x, y, id, isPlayer)` for scripted characters to be selected. Calling `new Character(...)` directly bypasses the scripted-class lookup.

## Using a different script class name

By default, the engine uses the character ID as the script class name. If the character ID and the script class name are different, set `scriptClass` in that character's JSON data to the registered class name.

For example, if the registered script class is `characters.CustomBF`:

```json
{
  "scriptClass": "characters.CustomBF"
}
```

The value must match the class name registered by Polymod; it is not the file's display name. Keep the script inside the active mod's `data/scripts/` directory.

## Generic scripted sprites

For a scripted class based on a regular `FlxSprite`, use `ScriptedFlxSprite` instead of `ScriptedCharacter`. The class must extend `ScriptedFlxSprite` so Polymod can register it.

The engine exposes the class through:

```haxe
ScriptedFlxSprite.scriptInit("ClassName", x, y)
```

## Troubleshooting

If a scripted character has no effect, check these items:

1. The intended mod is selected in the Mod Select menu.
2. The mod contains a valid `_polymod_meta.json`.
3. The file ends in `.hxc`, not `.hx`.
4. The class extends `scripting.ScriptedCharacter`, not `Character`.
5. The class name matches the character ID, or the character JSON has the correct `scriptClass` value.
6. The game creates the character through `Character.create()`, rather than directly calling `new Character()`.

On startup or when changing mods, the log reports how many `.hxc` character classes and scripted sprite classes Polymod registered. Check the `[Paths] Polymod .hxc` and `[Polymod]` log messages if loading fails.

## Compatibility

- `.hxc` files are loaded as Polymod HScript scripted classes.
- Existing `.hx` event scripts continue using Poop Engine's separate legacy script loader.
- Polymod is configured to scan `.hxc` for scripted classes; it does not reinterpret existing `.hx` event scripts.

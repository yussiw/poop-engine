# Classes de Script Haxe (.hxc)

A poop engine suporta classes por script através do sistema de classes HScript do Polymod. Esses arquivos usam a extensão `.hxc` e são diferentes dos antigos scripts de evento `.hx` da engine

## Requisitos

- Coloque o script dentro do mod selecionado no momento.
- O mod precisa ter um `_polymod_meta.json` válido.
- O script precisa usar a extensão `.hxc`.
- Classes de personagem por script devem estender `scripting.ScriptedCharacter`, **e não `Character` diretamente**.

esse ultimo ponto é importante: `ScriptedCharacter` estende a classe `Character` da engine e implementa a interface `HScriptedClass` do Polymod. É essa interface que permite ao polymod descobrir e registrar a classe. Uma classe que estende `Character` diretamente até pode ser interpretada como hscript, mas não será registrada como uma classe de personagem

## Localização do script

Pra um mod chamado qualquer, use esta estrutura:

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

O JSON do personagem e o script são arquivos separados:

- `data/characters/bfniku.json` define a imagem, as animações, os offsets e outros dados do personagem.
- `data/scripts/characters/bfniku.hxc` contém a classe hsript personalizada

selecione o mod no menu mod Select. A Poop Engine carrega as classes `.hxc` quando o mod ativo é inicializado ou trocado

## personagens por script

Um personagem por script precisa estender `ScriptedCharacter`. Importe usando o caminho completo do pacote:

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

salve este exemplo como:

```text
data/scripts/characters/bfniku.hxc
```

Quando o jogo cria um personagem com o ID `bfniku`, o `Character.create()` verifica as classes de personagem registradas. Se alguma tiver o nome solicitado, ele cria essa classe no lugar do `Character` normal.

**importante:** o código de criação de personagens da engine precisa usar `Character.create(x, y, id, isPlayer)` para que os personagens por script sejam selecionados. Chamar `new Character(...)` diretamente pula a busca pelas classes de script.

## Usando outro nome de classe

Por padrão, a engine usa o ID do personagem como nome da classe. Se o ID e o nome da classe forem diferentes, defina `scriptClass` nos dados json do personagem com o nome da classe registrada.

Por exemplo, se a classe registrada for `characters.CustomBF`:

```json
{
  "scriptClass": "characters.CustomBF"
}
```

O valor precisa ser igual ao nome da classe registrada pelo polymod; não é o nome de exibição do arquivo. Mantenha o script dentro da pasta `data/scripts/` do mod ativo.

## Sprites genéricos por script

Pra uma classe baseada em um `FlxSprite` comum, use `ScriptedFlxSprite` em vez de `ScriptedCharacter`. A classe precisa estender `ScriptedFlxSprite` para o polymod conseguir registrá-la

## Solucao de problemas

Se um personagem por script não tiver efeito, verifique:

1. O mod certo está selecionado no menu Mod Select.
2. O mod tem um `_polymod_meta.json` válido.
3. O arquivo termina em `.hxc`, e não em `.hx`.
4. A classe estende `scripting.ScriptedCharacter`, e não `Character`
5. O nome da classe é igual ao ID do personagem, ou o JSON do personagem tem o `scriptClass` correto.
6. O jogo cria o personagem com `Character.create()`, em vez de chamar `new Character()` diretamente

quando iniciar ou trocar de mod, o log mostra quantas classes de personagem `.hxc` e de sprite o Polymod registrou. Se o load falhar, confira as mensagens `[Paths] Polymod .hxc` e `[Polymod]` no log

## Compatibilidade

- Arquivos `.hxc` são carregados como classes HScript do Polymod.
- Os scripts de evento `.hx` existentes continuam usando o carregador antigo e separado da Poop Engine.
- O Polymod está configurado para procurar classes em arquivos `.hxc`; ele não reinterpreta os scripts de evento `.hx` existentes
# States de mod (estilo Codename Engine)

Tudo fica dentro da pasta do mod, em `data/`.

## 1. Script em cima de um state nativo

Crie `data/states/<NomeDoState>.hx`. Ele e anexado quando o state abre.
Funciona em: `TitleState`, `MainMenuState`, `OptionsState` (tambem valem os nomes antigos `title.hx`, `menu.hx`, `options.hx`).

Callbacks (os dois estilos funcionam, escolha um):

| Codename | Poop Engine |
|---|---|
| `create()` | `onCreate()` |
| `postCreate()` | `onCreatePost()` |
| `update(elapsed)` | `onUpdate(elapsed)` |
| `postUpdate(elapsed)` | `onUpdatePost(elapsed)` |
| `stepHit(step)` | `onStepHit(step)` |
| `beatHit(beat)` | `onBeatHit(beat)` |
| `destroy()` | `onDestroy()` |

## 2. State novo do zero (ModState)

Crie `data/states/MeuMenu.hx` e abra de qualquer script:

```haxe
switchState("MeuMenu");            // com transicao
switchState("MeuMenu", {nivel: 2}); // com dados (variavel `data` no script alvo)
FlxG.switchState(new ModState("MeuMenu")); // sem transicao
```

Se o nome for de um state nativo (menu, freeplay, options...), o nativo abre.
Para usar o script mesmo assim, use `new ModState("nome")` ou o redirecionamento abaixo.

Variaveis no script: `data`, `stateName`, `state`. Funcoes uteis: `add`, `remove`, `insert`,
`createSprite`, `createAnimated`, `createText`, `tween`, `timer`, `playSound`, `playMusic`, `switchState`...
Classes: `Alphabet`, `Controls`, `Paths`, `Conductor`, `FlxG`, `FlxSprite`, `FlxTween`...

O ModState ja chama `Controls.update()` todo frame: **nao chame no seu script**.

Exemplo minimo (menu com um item):

```haxe
var txt;
function create() {
    var bg = createSprite(0, 0, "menus/menuDesat");
    add(bg);
    txt = new Alphabet(0, 300, "jogar");
    txt.screenCenter(FlxAxes.X);
    add(txt);
}
function update(elapsed) {
    if (Controls.accept || Controls.tap) switchState("freeplay");
    if (Controls.back) switchState("title");
}
```

## 3. SubState novo (ModSubState)

```haxe
openSubState(new ModSubState("MeuPopup", {texto: "oi"}));
```

No script do popup, `close()` fecha. Mesmos callbacks do ModState.

## 4. Redirecionamento (trocar um menu inteiro)

`data/config/states.json`:

```json
{
  "TitleState": "MeuTitulo",
  "MainMenuState": "MeuMenu"
}
```

Sempre que a engine abrir o state nativo (inclusive o `TitleState` na inicializacao), abre
`data/states/MeuMenu.hx` no lugar. As chaves aceitam `MainMenuState`, `mainmenu` ou `menu`;
valem para `title`, `mainmenu`, `freeplay`, `options`, `credits`, `modselect`, `play`.

- Se o script alvo nao existir, abre o nativo normalmente.
- O proprio state de destino pode abrir o nativo: dentro de `MeuMenu`, `switchState("menu")` abre o menu original.

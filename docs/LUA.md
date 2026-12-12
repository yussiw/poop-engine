# Scripts Lua (LuaJIT)

## Onde colocar (em assets ou no mod)
`scripts/global.lua`, `scripts/global/*.lua`, `data/hud.lua`, `stages/<stage>.lua`,
`songs/<musica>/script.lua`, `songs/<musica>/modchart.lua`, `songs/<musica>/scripts/*.lua`

## Eventos
Os mesmos do .hx: `onCreate`, `onCreatePost`, `onUpdate`, `onBeatHit`, `onStepHit`, `onNoteHit`, `onMiss` etc.
Uma nota chega como tabela: `lane`, `strumTime`, `mustPress`, `sustainLength`.

## Funções
- `createSprite(nome, x, y, imagem)`, `createText(nome, x, y, largura, texto, tamanho)`
- `add(nome)`, `addHUD(nome)`, `remove(nome)`
- `getProperty("bf.alpha")`, `setProperty("camHUD.zoom", 1.1)`
- `tween("logo.x", destino, segundos, "quadOut", "aoTerminar")`
- `timer(segundos, "nomeDaFuncao", repeticoes)`
- `playSound(nome, volume)`, `playAnim(alvo, animacao)`, `cameraShake(forca, segundos)`
- `setVar`, `getVar`, `option`, `translate`, `cancelEvent`, `print`

## Exemplo
```lua
function onCreatePost()
    createText("oi", 20, 100, 0, "Ola do Lua!", 32)
    addHUD("oi")
    tween("oi.x", 300, 1, "quadOut")
end

function onBeatHit(beat)
    if beat % 4 == 0 then setProperty("camHUD.zoom", 1.05) end
end
```

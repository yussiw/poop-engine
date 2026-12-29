# Cutscenes

Crie `songs/<musica>/cutscene.json` (no assets ou no mod). Roda antes da contagem; toque ou Enter pula.

```json
{"steps": [
  {"do": "camera", "target": "dad", "time": 1},
  {"do": "anim", "target": "dad", "name": "singUP", "time": 0.6},
  {"do": "sound", "name": "tick", "time": 0.3},
  {"do": "call", "name": "minhaFuncao", "args": []},
  {"do": "camera", "target": "bf", "time": 1},
  {"do": "wait", "time": 0.5}
]}
```

# Tipos de nota

Charts da Psych com `"Hurt Note"`, `"Alt Animation"` e `"No Animation"` agora são reconhecidos.

# Video

Coloque em `videos/<nome>.mp4` (assets ou mod). Passo de cutscene: `{"do": "video", "name": "intro"}`. Em script: `playVideo("intro")`.

# Note skin

Coloque `images/game/notes/<skin>.png` e `.xml` (mesmos nomes de animacao da `default`).

```lua
function onCreatePost()
    setNoteSkin("pixel")          -- os dois
    setNoteSkin("fogo", "dad")    -- so o oponente
    setNoteSkin("gelo", "bf")     -- so o jogador
end
```

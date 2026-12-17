# Story Mode

Igual ao do FNF original (0.2.8): barra preta no topo, faixa amarela com 3 personagens,
lista de semanas embaixo, TRACKS à esquerda e seletor de dificuldade com setas.

## Semanas — `data/weeks/<id>.json`

```json
{
 "name": "Tutorial",
 "storyName": "",
 "order": 0,
 "songs": ["tutorial"],
 "weekCharacters": ["", "bf", "gf"],
 "locked": false
}
```

- `songs`: ids das músicas (pasta em `songs/`), tocadas em sequência. A pontuação soma e fica salva por semana + dificuldade.
- `weekCharacters`: `[oponente, bf, gf]`. Vazio (`""`) esconde o personagem.
- `storyName`: texto no canto direito de cima.
- `order`: ordem na lista. `locked: true` mostra o cadeado.
- `difficulties` (opcional): senão usa as dificuldades da primeira música (`meta.json`).
- Imagem do título da semana: `images/storymenu/<id>.png` (opcional; sem ela o nome é escrito com o Alphabet).

## Personagens do menu — `data/storymenu/menucharacters/<id>.json`

Mesmo formato da Psych: `image`, `position` [x, y], `scale`, `idle_anim`, `confirm_anim`, `antialiasing`.
O spritesheet fica em `images/storymenu/menucharacters/<image>.png/.xml`.

## Controles

Cima/baixo troca a semana, esquerda/direita a dificuldade, Enter começa, Esc volta.
No toque: toque numa semana (ou arraste pra cima/baixo), toque nas setas pra dificuldade,
arraste pra direita pra voltar.

# Personagens com Texture Atlas (Adobe Animate / BetterTextureAtlas)

Em vez de `"image"` (Sparrow), use `"atlas": "characters/dad"` — pasta em `images/` com
`Animation.json` + `spritemap1.json/png`. Cada animação aponta pra um **frame label** da timeline
(`"label"`) ou pra um símbolo (`"symbol"`), com `"indices"` opcional (relativos ao label):

```json
{"name": "singLEFT", "label": "Left", "fps": 24, "loop": false, "offsets": [0, 0]}
{"name": "danceLeft", "label": "Idle", "indices": [0,1,2,3,4,5,6,7,8,9,10,11,12,13,14]}
```

Se existirem `danceLeft` e `danceRight`, o personagem alterna entre eles a cada beat (estilo GF).

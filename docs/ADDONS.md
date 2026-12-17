# Add-ons

Ficam em `addons/`, ao lado de `mods/`. Cada add-on e uma pasta com a mesma estrutura de um mod.
Todos ficam sempre ativos, com qualquer mod escolhido (ou nenhum). Nao precisa de `_polymod_meta.json`.

```
addons/meu-addon/
  data/states/global.hx    -> roda nos menus (exceto editores e gameplay)
  scripts/global.hx        -> roda em toda musica (tambem .lua)
  images/...               -> substitui/adiciona assets
```

- Scripts **se somam**: o do mod (ou base) e o de cada add-on rodam, nessa ordem.
- Outros arquivos (imagens, sons, json): mod ativo > add-ons (ordem alfabetica) > base.
- Pasta comecando com `.` fica desativada (ex.: `.meu-addon`).
- Em freeplay, story mode, creditos e selecao de mods so ha `onCreate`, `onCreatePost`,
  `onUpdate`, `onUpdatePost` e `onDestroy` (sem `onBeatHit`/`onStepHit`).
- Classes `.hxc` ainda nao sao carregadas de add-ons.

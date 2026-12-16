# Caderno Macro Brasil

Dossiês e briefings semanais sobre **juros, câmbio, inflação e dinâmica fiscal** no Brasil,
produzidos por um fluxo multiagente no [herdr](https://herdr.dev) e publicados no GitHub Pages:

**https://ichirofsk.github.io/estudos-macro-brasil/**

- `_dossies/` · os quatro dossiês de base (Markdown com front matter)
- `_briefings/` · briefing semanal, toda segunda de manhã
- `_data/series.json` · séries dos gráficos; `_data/painel.yml` · painel da home
- `assets/` · CSS editorial (tela e impressão A4) e JS dos gráficos e da exportação em PDF
- `herdr/` · prompts, agentes e orquestrador · veja [herdr/README.md](herdr/README.md)
- `pipeline/` · o que cada agente produziu em cada rodada (auditoria das fontes)

## Exportar em PDF
Em qualquer página: **Exportar PDF** (página inteira), **Escolher seções…** (monta um resumo) ou
**PDF desta seção** ao lado de cada título. Escolha *Salvar como PDF* na janela de impressão.

## Rodar o site localmente
```bash
bundle install
bundle exec jekyll serve
# http://localhost:4000/estudos-macro-brasil/
```

Material de estudo pessoal; não é recomendação de investimento.

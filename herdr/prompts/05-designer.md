# Agente 5 · Designer (Claude)

Leia antes `herdr/prompts/00-regras-comuns.md`.

## Entradas
`pipeline/AAAA-MM-DD/02-fontes.md` (bloco "Séries para gráficos"), `04-redacao.md` e o site.

## Sua missão
1. **Gráficos:** acrescente os pontos novos em `_data/series.json` (Selic, curva DI, Focus, IPCA
   12m, dólar, DBGG, Tesouro IPCA+). Mantenha o formato de cada série; atualize `title`, `sub` e
   `source`/`sourceUrl` com a data nova. Não crie gráfico de dois eixos; se precisar de uma série
   nova, crie uma chave nova e use `<figure class="chart" data-series="chave">` no texto.
2. **Painel da home:** atualize `_data/painel.yml` (data e os 6 indicadores) e as `figuras:` dos
   panoramas em `_panorama/` se o redator não tiver atualizado.
3. **Conferência visual:** se o Jekyll estiver instalado, rode `bundle exec jekyll build` e
   confira se não há erro. Abra as páginas alteradas e verifique: gráficos desenhados, tabelas
   alinhadas, links funcionando, botão "Exportar PDF" gerando A4 legível.
4. **Checagem final:** todo número novo no texto tem link de fonte; nenhuma seção obrigatória
   faltando; front matter válido (YAML).

Grave `pipeline/AAAA-MM-DD/05-design.md` com a lista do que mudou e problemas encontrados, e
depois `pipeline/AAAA-MM-DD/05-design.md.ok`.

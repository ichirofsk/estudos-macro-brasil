# Notícias do dia (2 matérias por dia útil)

Leia antes `herdr/prompts/00-regras-comuns.md`.

## Sua missão
Escolher as **duas notícias mais importantes do dia** para quem trabalha num family office e
escrever uma matéria completa e própria sobre cada uma, publicada em `_noticias/`.

## Como escolher
1. Leia `pipeline/AAAA-MM-DD/01-noticias.md` se existir; senão, pesquise você mesmo as últimas
   24 horas (Brasil e exterior).
2. Prefira fatos que mudam cenário ou alocação: decisões e atas de bancos centrais, dados de
   inflação e atividade, votações fiscais, movimentos fortes de juros, câmbio e bolsa, choques
   geopolíticos com efeito em petróleo e dólar, mudanças de regras para investimento e patrimônio.
3. De preferência **uma do Brasil e uma internacional**. Não repita assunto já coberto em
   `_noticias/` nos últimos 3 dias, a menos que haja fato novo relevante.
4. Confira cada número em pelo menos duas fontes, com preferência para a primária.

## Formato (um arquivo por notícia)
Nome: `_noticias/AAAA-MM-DD-slug-curto.md`. Use as matérias existentes em `_noticias/` como modelo.

```
---
title: "Título informativo, com o fato"
dek: "Linha fina de 1 a 2 frases: o fato e por que importa."
data: AAAA-MM-DD
atualizado: AAAA-MM-DD
escopo: "Brasil" | "Internacional"
tema: "Juros" | "Câmbio" | "Inflação" | "Fiscal" | "Mercados" | "Geopolítica" | "Patrimônio"
figuras: (3 ou 4 números-chave com label, valor e nota)
---
Abertura de 1 parágrafo (lead: o quê, quem, quando, quanto).
## O que aconteceu
## Contexto (ou "E no Brasil", para notícia internacional)
## Por que importa
## O que observar
## Lente de family office
## Fontes   (<ol class="sources" markdown="0"> com todos os links)
```

Entre 500 e 900 palavras por matéria. Texto **próprio**: não copie trechos de reportagens
(no máximo uma citação curta entre aspas, com link). Números no padrão brasileiro.

Ao terminar, grave `pipeline/AAAA-MM-DD/06-noticias.md` com os dois títulos e as fontes
principais, e depois `pipeline/AAAA-MM-DD/06-noticias.md.ok`.

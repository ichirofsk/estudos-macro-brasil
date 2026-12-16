---
layout: default
title: Método
permalink: /metodologia/
---
<div class="plain prose-plain" markdown="1">

<div class="home__eyebrow">Método</div>

# Como o caderno é produzido

O conteúdo é gerado por um fluxo de cinco agentes orquestrado pelo [herdr](https://herdr.dev), um multiplexador de terminal que entende o estado de cada agente (trabalhando, bloqueado, pronto). Cada agente roda em um painel próprio, lê as instruções em `herdr/prompts/` e entrega um arquivo para o próximo.

| Etapa | Agente | Entrega |
|---|---|---|
| 1. Batedor de notícias | Grok | Notícias e posts do X das últimas 24 a 72 horas (Copom, Focus, IPCA, dólar, arcabouço, Tesouro) |
| 2. Pesquisador de fontes primárias | Gemini | Atas, RPM, Focus, IBGE, Tesouro, IFI, relatórios de bancos e gestoras, com números e links |
| 3. Curador | Claude (conta i12) | Deduplica, confere números entre fontes, dá nota de relevância de 1 a 5 e marca conflitos |
| 4. Professor e redator | Claude | Escreve ou atualiza dossiês e o briefing: conceito, Brasil hoje, mercado, glossário, 5 perguntas |
| 5. Designer | Claude | Atualiza séries dos gráficos, painel da home e confere layout e impressão |
| Notícias do dia | Claude (rotina diária) | Duas matérias próprias por dia útil, com links para as fontes |

As etapas 1 e 2 rodam em paralelo; 3, 4 e 5 em sequência. Tudo fica registrado em `pipeline/AAAA-MM-DD/`, então dá para auditar de onde veio cada número.

## Regras editoriais

- Todo número tem data e fonte linkada. Fonte primária (BCB, IBGE, Tesouro, IFI, B3) sempre que existir; imprensa só para contexto ou quando a primária não estiver disponível.
- Quando duas fontes divergem, o curador registra o conflito e o redator usa a primária.
- Opinião fica separada de fato, em caixas de “leitura”.
- Toda análise passa pela lente de family office: o que muda na alocação, se o fato altera fundamentos ou só o prêmio de risco, e o efeito na internacionalização do patrimônio.
- Texto próprio: reportagens são resumidas e linkadas, nunca copiadas.
- Material de estudo pessoal: não é recomendação de investimento.

## Exportar em PDF

Em qualquer dossiê ou briefing, use **Exportar PDF** para a página inteira, **Escolher seções…** para montar um resumo com só o que interessa, ou **PDF desta seção** ao lado de cada título. O navegador abre a janela de impressão; escolha *Salvar como PDF*. O layout de impressão usa A4, tinta preta, links por extenso e respostas da autoavaliação abertas.

</div>

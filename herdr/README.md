# Fluxo multiagente no herdr

Este diretório guarda tudo o que o [herdr](https://herdr.dev) precisa para produzir o Caderno Macro Brasil:
os prompts de cada agente, a lista de agentes e o script que orquestra a rodada.

```
herdr/
├── agentes.json             quem roda em cada painel (tipo, argumentos, variáveis)
├── config.toml              trecho sugerido para %APPDATA%\herdr\config.toml
├── prompts/
│   ├── 00-regras-comuns.md  regras de dados e segurança para todos
│   ├── 01-batedor.md        Grok: notícias e X das últimas 72h
│   ├── 02-pesquisador.md    Gemini (Antigravity CLI): fontes primárias (BCB, IBGE, Tesouro, IFI, B3)
│   ├── 03-curador.md        Claude i12: deduplica, confere números, nota de relevância
│   ├── 04-redator.md        Claude: escreve dossiês e o briefing
│   ├── 05-designer.md       Claude: gráficos, painel e conferência visual
│   └── 06-noticias.md       Claude: 2 matérias do dia em _noticias/
└── scripts/
    ├── rodar-fluxo.ps1      orquestrador (abre a aba da rodada, dispara e espera cada etapa)
    └── agendar-briefing.ps1 agenda o briefing toda segunda às 06:30
```

## Como a rodada funciona

```
 ┌───────────────┐   ┌──────────────────┐
 │ 1. Batedor    │   │ 2. Pesquisador   │   (em paralelo)
 │    Grok       │   │ Gemini/Antigrav. │
 └──────┬────────┘   └────────┬─────────┘
        └──────────┬──────────┘
            ┌──────▼───────┐
            │ 3. Curador   │  Claude (conta i12)
            └──────┬───────┘
            ┌──────▼───────┐
            │ 4. Redator   │  Claude
            └──────┬───────┘
            ┌──────▼───────┐
            │ 5. Designer  │  Claude
            └──────┬───────┘
                   ▼
        git commit + push  →  GitHub Pages
```

Cada agente lê o arquivo do anterior em `pipeline/AAAA-MM-DD/` e grava o seu. Quando termina, cria
um marcador `.ok`; o script usa esse marcador e o estado do agente no herdr (`agent wait`) para
seguir para a próxima etapa. Se um agente ficar **bloqueado** pedindo aprovação, o script avisa no
terminal e o herdr mostra o aviso no painel: aprove e a rodada continua.

## Instalação (uma vez, no Windows)

1. **herdr** (beta no Windows), no PowerShell:
   ```powershell
   powershell -ExecutionPolicy Bypass -c "irm https://herdr.dev/install.ps1 | iex"
   herdr --version
   ```
2. **Agentes** (cada um com login próprio):
   ```powershell
   npm install -g @anthropic-ai/claude-code   # claude
   npm install -g @google/gemini-cli          # gemini
   npm install -g @vibe-kit/grok-cli          # grok (ou o Grok CLI que você já usa)
   ```
   Faça login uma vez em cada: rode `claude`, `gemini` e `grok` e siga o fluxo de autenticação.
3. **Segunda conta do Claude (i12).** O Claude Code guarda a sessão na pasta indicada por
   `CLAUDE_CONFIG_DIR`. Crie uma pasta separada e faça login nela com a conta i12:
   ```powershell
   $env:CLAUDE_CONFIG_DIR = "$env:USERPROFILE\.claude-i12"; claude
   # faça /login com a conta i12 e saia
   Remove-Item Env:CLAUDE_CONFIG_DIR
   ```
   O `agentes.json` já aponta o painel do curador para essa pasta.
4. **Integrações do herdr** (melhora a detecção de estado e retoma sessões):
   ```powershell
   herdr integration install claude
   herdr integration install grok
   herdr integration status
   ```
5. **Clone o repositório** e, opcionalmente, copie os trechos de `herdr/config.toml` para
   `%APPDATA%\herdr\config.toml` (ajuste o caminho no atalho `prefix+alt+m`).

## Rodar

Abra o herdr (`herdr`) para subir o servidor e, em qualquer terminal:

> Se o Windows disser que "a execução de scripts foi desabilitada", use o atalho `.\rodar.cmd`
> na raiz do repositório (ele chama o PowerShell com `-ExecutionPolicy Bypass` só para este
> script), por exemplo `.\rodar.cmd -Modo noticias`.

```powershell
cd $HOME\estudos-macro-brasil

# briefing semanal, revisando antes de publicar
.\herdr\scripts\rodar-fluxo.ps1 -Modo briefing

# atualizar dois dossiês e já publicar
.\herdr\scripts\rodar-fluxo.ps1 -Modo dossie -Temas juros,fiscal -Publicar

# atualizar o panorama Brasil/Internacional
.\herdr\scripts\rodar-fluxo.ps1 -Modo panorama -Publicar

# 2 notícias do dia (Grok + Claude), revisar e publicar
.\herdr\scripts\rodar-fluxo.ps1 -Modo noticias

# agendar o briefing de segunda às 06:30 (publica sozinho)
.\herdr\scripts\agendar-briefing.ps1
```

Tudo acontece no workspace **`caderno-macro`** do herdr (o script cria se não existir e não mexe em
nenhum outro workspace). Cada rodada abre uma aba nova, `rodada <modo> HHMM`, com um painel por
agente; os agentes ganham nomes como `batedor-1930`, para não colidir com rodadas anteriores. Ao
começar, o script fecha as abas `rodada ...` antigas que não têm agente trabalhando. Você pode
acompanhar cada agente, conversar com ele no painel ou corrigir o rumo; o orquestrador só segue
quando o marcador `.ok` aparece.

Na primeira vez que cada agente abre nesta pasta, o script responde sozinho ao "confiar nesta
pasta?" do Claude e do Gemini. Se algum agente estiver sem login, o script para e diz em qual
painel entrar.

**Antes da primeira rodada real**, rode a checagem: ela abre Grok, Gemini, Claude i12 e Claude
numa aba de teste, confere se todos ficaram prontos e fecha, sem enviar prompt (não gasta créditos):

```powershell
.\rodar.cmd -SoChecar
```

## Notícias diárias na nuvem

Além do modo `noticias` local, uma rotina agendada no Claude (na nuvem) publica as 2 notícias do
dia em todo dia útil, mesmo com o PC desligado, seguindo `herdr/prompts/06-noticias.md`. Se você
preferir rodar só pelo herdr, peça para desativar a rotina.

## Ajustes comuns

- **Mais autonomia ou mais controle.** Os argumentos de cada agente estão em `agentes.json`. Por
  padrão Grok e Claude rodam com `--permission-mode acceptEdits` (editam arquivos sem perguntar),
  o Claude também pode usar WebFetch/WebSearch sem perguntar e o Gemini roda com
  `--approval-mode auto_edit` liberando `web_fetch` e `google_search`. Qualquer outro comando
  pede aprovação: o script avisa no terminal e espera você aprovar no painel.
- **Trocar o modelo de um papel.** Mude `kind` em `agentes.json` (é o tipo que o herdr reconhece
  e o executável). Tipos aceitos: `herdr agent` lista todos.
- **Outro workspace.** `-Workspace nome` usa (ou cria) outro workspace do herdr.
- **Para ver o que o herdr está vendo num painel:** `herdr agent explain <painel> --json` e
  `herdr pane read <painel> --source visible`.
- **Tempo limite** por etapa: `-TimeoutMinutos 60`.

> Testado no herdr 0.9.5 (Windows) com Grok Build 1.0, Antigravity CLI 1.5 e Claude Code 2.1.
> Para usar o Gemini CLI no lugar do Antigravity, troque o `kind` do pesquisador para `gemini`
> com `args` `["--approval-mode","auto_edit"]` e faça login nele uma vez.

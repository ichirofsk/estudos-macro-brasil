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
│   ├── 02-pesquisador.md    Gemini: fontes primárias (BCB, IBGE, Tesouro, IFI, B3)
│   ├── 03-curador.md        Claude i12: deduplica, confere números, nota de relevância
│   ├── 04-redator.md        Claude: escreve dossiês e o briefing
│   ├── 05-designer.md       Claude: gráficos, painel e conferência visual
│   └── 06-noticias.md       Claude: 2 matérias do dia em _noticias/
└── scripts/
    ├── rodar-fluxo.ps1      orquestrador (cria o workspace, dispara e espera cada etapa)
    └── agendar-briefing.ps1 agenda o briefing toda segunda às 06:30
```

## Como a rodada funciona

```
 ┌───────────────┐   ┌──────────────────┐
 │ 1. Batedor    │   │ 2. Pesquisador   │   (em paralelo)
 │    Grok       │   │    Gemini        │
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

O script cria o workspace `macro-AAAA-MM-DD` com cinco painéis. Você pode acompanhar cada agente
trabalhando, conversar com ele no painel ou corrigir o rumo; o orquestrador só segue quando o
marcador `.ok` aparece.

## Notícias diárias na nuvem

Além do modo `noticias` local, uma rotina agendada no Claude (na nuvem) publica as 2 notícias do
dia em todo dia útil, mesmo com o PC desligado, seguindo `herdr/prompts/06-noticias.md`. Se você
preferir rodar só pelo herdr, peça para desativar a rotina.

## Ajustes comuns

- **Mais autonomia ou mais controle.** Os argumentos de cada agente estão em `agentes.json`. Por
  padrão o Claude roda com `--permission-mode acceptEdits` (edita arquivos sem perguntar, mas pede
  permissão para comandos) e o Gemini com `--approval-mode auto_edit`.
- **Trocar o modelo de um papel.** Mude `kind` e `comando` em `agentes.json`. O herdr detecta
  Claude Code, Grok CLI, Gemini CLI, Codex, OpenCode e outros.
- **Se `herdr agent start` não reconhecer um tipo**, o script digita o `comando` no painel como
  alternativa. Para conferir o que o herdr está vendo: `herdr agent explain w1:p1 --json`.
- **Tempo limite** por etapa: `-TimeoutMinutos 60`.

> O orquestrador foi testado com um herdr simulado (mesmos comandos e formato JSON da
> [referência de CLI](https://herdr.dev/tui/docs/cli-reference/)). Na primeira rodada real,
> acompanhe os painéis: se alguma flag de agente mudar de versão, ajuste em `agentes.json`.

<#
.SYNOPSIS
  Orquestra o fluxo multiagente do Caderno Macro Brasil dentro do herdr.

.DESCRIPTION
  Cria um workspace no herdr com cinco painéis (batedor/Grok, pesquisador/Gemini,
  curador/Claude i12, redator/Claude, designer/Claude), envia a cada agente o seu prompt
  e espera cada etapa terminar. Etapas 1 e 2 rodam em paralelo; 3, 4 e 5 em sequência.
  Cada agente grava um arquivo em pipeline\AAAA-MM-DD\ e um marcador .ok ao terminar.

.PARAMETER Modo
  briefing (padrão): gera o briefing semanal em _briefings\.
  dossie: atualiza os dossiês dos temas escolhidos em _dossies\.
  panorama: atualiza as páginas de panorama (Brasil e Internacional) em _panorama\.
  noticias: só batedor (Grok) + redator de notícias (Claude): 2 matérias do dia em _noticias\.

.PARAMETER Temas
  juros, cambio, inflacao, fiscal (padrão: todos).

.PARAMETER Publicar
  Ao final, faz commit e push para o GitHub (o GitHub Pages publica sozinho).
  Sem esta opção, o script só mostra o diff para você revisar.

.EXAMPLE
  .\herdr\scripts\rodar-fluxo.ps1 -Modo briefing -Publicar
  .\herdr\scripts\rodar-fluxo.ps1 -Modo dossie -Temas juros,fiscal
#>
[CmdletBinding()]
param(
  [ValidateSet('briefing', 'dossie', 'panorama', 'noticias')] [string] $Modo = 'briefing',
  [string[]] $Temas = @('juros', 'cambio', 'inflacao', 'fiscal'),
  [switch] $Publicar,
  [int] $TimeoutMinutos = 45
)

$ErrorActionPreference = 'Stop'
# aceita -Temas juros,fiscal  ou  -Temas "juros,fiscal"  (inclusive via rodar.cmd)
$Temas = @($Temas | ForEach-Object { $_ -split '[,; ]+' } | Where-Object { $_ } | ForEach-Object { $_.Trim().ToLower() })
$validos = @('juros', 'cambio', 'inflacao', 'fiscal')
$invalidos = @($Temas | Where-Object { $validos -notcontains $_ })
if ($invalidos.Count -gt 0) { throw "Tema(s) inválido(s): $($invalidos -join ', '). Use: $($validos -join ', ')." }
# UTF-8 para acentos nos prompts enviados ao herdr (Windows PowerShell 5.1 usa outra codificação por padrão)
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$Repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$Hoje = Get-Date -Format 'yyyy-MM-dd'
$Pasta = Join-Path $Repo "pipeline\$Hoje"
New-Item -ItemType Directory -Force -Path $Pasta | Out-Null
$Agentes = Get-Content (Join-Path $Repo 'herdr\agentes.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$TimeoutMs = $TimeoutMinutos * 60 * 1000

# ---------------------------------------------------------------- pré-checagem dos CLIs
# O herdr só abre o programa no painel; se o CLI não estiver instalado, o painel fica parado.
$Instalar = @{
  grok   = 'veja como você instalou o Grok CLI no fluxo do efix'
  gemini = 'npm install -g @google/gemini-cli   (depois rode "gemini" uma vez para fazer login)'
  claude = 'npm install -g @anthropic-ai/claude-code   (depois rode "claude" uma vez para fazer login)'
}
$usados = if ($Modo -eq 'noticias') { @('batedor', 'noticias') } else { @('batedor', 'pesquisador', 'curador', 'redator', 'designer') }
$faltando = @()
foreach ($n in $usados) {
  $kind = $Agentes.$n.kind
  if (-not (Get-Command $kind -ErrorAction SilentlyContinue)) {
    if ($n -eq 'pesquisador' -and (Get-Command claude -ErrorAction SilentlyContinue)) {
      Write-Warning "Gemini CLI não encontrado. O pesquisador vai rodar no Claude nesta rodada. Para usar o Gemini: $($Instalar.gemini)"
      $Agentes.pesquisador.kind = 'claude'
      $Agentes.pesquisador.args = @('--permission-mode', 'acceptEdits')
      $Agentes.pesquisador.comando = 'claude --permission-mode acceptEdits'
    } else {
      $faltando += $kind
    }
  }
}
$faltando = @($faltando | Select-Object -Unique)
if ($faltando.Count -gt 0) {
  $msg = "CLI(s) não encontrado(s) no PATH: $($faltando -join ', ').`n" + (($faltando | ForEach-Object { "  $_ -> $($Instalar[$_])" }) -join "`n") +
         "`nInstale, feche e abra o terminal (ou o herdr) e rode de novo."
  throw $msg
}

function Write-Etapa($msg) { Write-Host ("[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $msg) -ForegroundColor Cyan }

function Invoke-Herdr {
  param([Parameter(ValueFromRemainingArguments = $true)] [string[]] $HArgs)
  $out = & herdr @HArgs 2>&1 | Out-String
  if ($LASTEXITCODE -ne 0) { throw "herdr $($HArgs -join ' ') falhou:`n$out" }
  return $out
}

function Get-EnvArgs($agente) {
  $list = @()
  if ($agente.env) {
    foreach ($p in $agente.env.PSObject.Properties) {
      $list += '--env'
      $list += ('{0}={1}' -f $p.Name, [Environment]::ExpandEnvironmentVariables($p.Value))
    }
  }
  return $list
}

function Start-Agente($nome, $pane) {
  $a = $Agentes.$nome
  $argsStart = @('agent', 'start', $nome, '--kind', $a.kind, '--pane', $pane)
  if ($a.args -and $a.args.Count -gt 0) { $argsStart += '--'; $argsStart += $a.args }
  try {
    Invoke-Herdr @argsStart | Out-Null
  } catch {
    Write-Warning "agent start falhou para $nome; digitando o comando no painel. ($_)"
    Invoke-Herdr pane run $pane $a.comando | Out-Null
    Start-Sleep -Seconds 8
  }
}

function Send-Prompt($nome, $pane) {
  $a = $Agentes.$nome
  $temasTxt = $Temas -join ', '
  $texto = "Hoje é $Hoje. Modo: $Modo. Temas: $temasTxt. Pasta da rodada: pipeline/$Hoje/. " +
           "Leia herdr/prompts/00-regras-comuns.md e depois $($a.prompt) e execute a tarefa. " +
           "Grave a saída em pipeline/$Hoje/$($a.saida) e, por último, o marcador pipeline/$Hoje/$($a.saida).ok."
  Invoke-Herdr agent prompt $pane $texto | Out-Null
}

function Wait-Agente($nome, $pane) {
  $ok = Join-Path $Pasta ($Agentes.$nome.saida + '.ok')
  $limite = (Get-Date).AddMilliseconds($TimeoutMs)
  while (-not (Test-Path $ok)) {
    if ((Get-Date) -gt $limite) { throw "Tempo esgotado esperando $nome ($pane)." }
    # espera o agente parar de trabalhar (pronto ou bloqueado pedindo aprovação)
    try { Invoke-Herdr agent wait $pane --until done --until idle --until blocked --timeout 120000 | Out-Null } catch { }
    $estado = ''
    try { $estado = Invoke-Herdr agent explain $pane --json } catch { }
    if ($estado -match '"blocked"') {
      Write-Warning "$nome está BLOQUEADO pedindo aprovação no painel $pane. Aprove no herdr; continuo esperando."
      Start-Sleep -Seconds 20
    } elseif (-not (Test-Path $ok)) {
      Start-Sleep -Seconds 10
    }
  }
  Write-Etapa "$nome terminou -> $($Agentes.$nome.saida)"
}

# ---------------------------------------------------------------- layout
Write-Etapa "Criando workspace no herdr (modo $Modo, temas: $($Temas -join ', '))"
$ws = Invoke-Herdr workspace create --cwd $Repo --label "macro-$Hoje" --focus | ConvertFrom-Json
$pBatedor = $ws.result.root_pane.pane_id

function New-Pane($de, $direcao, $nome) {
  $splitArgs = @('pane', 'split', $de, '--direction', $direcao, '--cwd', $Repo, '--no-focus') + (Get-EnvArgs $Agentes.$nome)
  return ((Invoke-Herdr @splitArgs) | ConvertFrom-Json).result.pane.pane_id
}
if ($Modo -eq 'noticias') {
  $pNoticias = New-Pane $pBatedor 'right' 'noticias'
  $Paineis = [ordered]@{ batedor = $pBatedor; noticias = $pNoticias }
  $Paineis.GetEnumerator() | ForEach-Object { Write-Etapa ("  {0,-12} {1}" -f $_.Key, $_.Value) }
  foreach ($n in $Paineis.Keys) { Start-Agente $n $Paineis[$n] }
  Start-Sleep -Seconds 5
  Write-Etapa 'Etapa 1: batedor (Grok), últimas 24h'
  Send-Prompt 'batedor' $pBatedor
  Wait-Agente 'batedor' $pBatedor
  Write-Etapa 'Etapa 2: redator de notícias (Claude), 2 matérias'
  Send-Prompt 'noticias' $pNoticias
  Wait-Agente 'noticias' $pNoticias
} else {
  $pPesquisador = New-Pane $pBatedor 'right' 'pesquisador'
  $pCurador     = New-Pane $pBatedor 'down'  'curador'
  $pRedator     = New-Pane $pPesquisador 'down' 'redator'
  $pDesigner    = New-Pane $pRedator 'right' 'designer'

  $Paineis = [ordered]@{
    batedor = $pBatedor; pesquisador = $pPesquisador; curador = $pCurador; redator = $pRedator; designer = $pDesigner
  }
  $Paineis.GetEnumerator() | ForEach-Object { Write-Etapa ("  {0,-12} {1}" -f $_.Key, $_.Value) }

  foreach ($n in $Paineis.Keys) { Start-Agente $n $Paineis[$n] }
  Start-Sleep -Seconds 5

  # ---------------------------------------------------------------- etapas 1 e 2 (paralelo)
  Write-Etapa 'Etapa 1+2: batedor (Grok) e pesquisador (Gemini) em paralelo'
  Send-Prompt 'batedor' $pBatedor
  Send-Prompt 'pesquisador' $pPesquisador
  Wait-Agente 'batedor' $pBatedor
  Wait-Agente 'pesquisador' $pPesquisador

  # ---------------------------------------------------------------- etapa 3
  Write-Etapa 'Etapa 3: curador (Claude i12)'
  Send-Prompt 'curador' $pCurador
  Wait-Agente 'curador' $pCurador

  # ---------------------------------------------------------------- etapa 4
  Write-Etapa 'Etapa 4: professor e redator (Claude)'
  Send-Prompt 'redator' $pRedator
  Wait-Agente 'redator' $pRedator

  # ---------------------------------------------------------------- etapa 5
  Write-Etapa 'Etapa 5: designer (Claude)'
  Send-Prompt 'designer' $pDesigner
  Wait-Agente 'designer' $pDesigner
}

# ---------------------------------------------------------------- revisão e publicação
Push-Location $Repo
try {
  git add -A _dossies _briefings _panorama _noticias _data assets pipeline index.html | Out-Null
  Write-Etapa 'Mudanças desta rodada:'
  git --no-pager diff --cached --stat
  if ($Publicar) {
    $msg = switch ($Modo) {
      'briefing' { "Briefing semanal $Hoje" }
      'noticias' { "Notícias do dia $Hoje" }
      'panorama' { "Atualiza panorama $Hoje" }
      default    { "Atualiza dossiês ($($Temas -join ', ')) $Hoje" }
    }
    git commit -m $msg | Out-Null
    git push
    Write-Etapa 'Publicado. O GitHub Pages atualiza em 1 a 2 minutos.'
  } else {
    Write-Etapa 'Revise as mudanças (git diff --cached). Para publicar: git commit -m "..." ; git push'
  }
} finally { Pop-Location }

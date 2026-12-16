<#
.SYNOPSIS
  Orquestra o fluxo multiagente do Caderno Macro Brasil dentro do herdr.

.DESCRIPTION
  Usa o workspace "caderno-macro" do herdr (cria se não existir) e abre nele uma aba nova por
  rodada, com um painel por agente: batedor/Grok, pesquisador/Gemini, curador/Claude i12,
  redator/Claude e designer/Claude. Envia a cada agente o seu prompt e espera cada etapa
  terminar. Etapas 1 e 2 rodam em paralelo; 3, 4 e 5 em sequência.
  Cada agente grava um arquivo em pipeline\AAAA-MM-DD\ e um marcador .ok ao terminar.
  Não mexe em nenhum outro workspace do herdr.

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

.PARAMETER Workspace
  Nome (label) do workspace do herdr onde as rodadas acontecem. Padrão: caderno-macro.

.PARAMETER SoChecar
  Só confere herdr, agentes e logins, abre os agentes numa aba de teste e fecha. Não envia
  nenhum prompt (não gasta créditos).

.EXAMPLE
  .\rodar.cmd -Modo noticias
  .\rodar.cmd -Modo dossie -Temas juros,fiscal -Publicar
  .\rodar.cmd -SoChecar
#>
[CmdletBinding()]
param(
  [ValidateSet('briefing', 'dossie', 'panorama', 'noticias')] [string] $Modo = 'briefing',
  [string[]] $Temas = @('juros', 'cambio', 'inflacao', 'fiscal'),
  [switch] $Publicar,
  [int] $TimeoutMinutos = 45,
  [string] $Workspace = 'caderno-macro',
  [switch] $SoChecar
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
$Rodada = Get-Date -Format 'HHmm'
$Pasta = Join-Path $Repo "pipeline\$Hoje"
$Agentes = Get-Content (Join-Path $Repo 'herdr\agentes.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$TimeoutMs = $TimeoutMinutos * 60 * 1000

function Write-Etapa($msg) { Write-Host ("[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $msg) -ForegroundColor Cyan }

# Chama o herdr e devolve o JSON já convertido. Erros do herdr (JSON no stderr) viram uma
# exceção com o código do erro em .Data.Codigo, sem o "NativeCommandError" do PowerShell 5.1.
function Invoke-Herdr {
  param([Parameter(ValueFromRemainingArguments = $true)] [string[]] $HArgs)
  $antes = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try {
    $out = (& herdr @HArgs 2>&1 | ForEach-Object { "$_" }) -join "`n"
    $code = $LASTEXITCODE
  } finally { $ErrorActionPreference = $antes }
  $json = $null
  $ini = $out.IndexOf('{')
  if ($ini -ge 0) { try { $json = $out.Substring($ini) | ConvertFrom-Json } catch { } }
  if ($code -ne 0) {
    $codigo = if ($json -and $json.error) { $json.error.code } else { "exit $code" }
    $ex = [System.Exception]::new("herdr $($HArgs[0..1] -join ' ') falhou [$codigo]: $out")
    $ex.Data['Codigo'] = $codigo
    throw $ex
  }
  return $json
}

function Get-CodigoErro($err) {
  $e = $err.Exception
  while ($e) { if ($e.Data -and $e.Data.Contains('Codigo')) { return $e.Data['Codigo'] }; $e = $e.InnerException }
  return ''
}

# ---------------------------------------------------------------- pré-checagem (não gasta créditos)
function Test-Requisitos($papeis) {
  $falhas = @()
  if (-not (Get-Command herdr -ErrorAction SilentlyContinue)) { throw 'herdr não está no PATH. Instale: https://herdr.dev' }
  try { Invoke-Herdr workspace list | Out-Null } catch {
    throw 'O servidor do herdr não está rodando. Abra o herdr (comando: herdr) e rode de novo.'
  }
  $kinds = @($papeis | ForEach-Object { $Agentes.$_.kind } | Select-Object -Unique)
  foreach ($k in $kinds) {
    if (-not (Get-Command $k -ErrorAction SilentlyContinue)) {
      $falhas += switch ($k) {
        'gemini' { 'Gemini CLI não instalado: npm install -g @google/gemini-cli' }
        'claude' { 'Claude Code não instalado: npm install -g @anthropic-ai/claude-code' }
        'grok'   { 'Grok CLI não instalado.' }
        default  { "Comando '$k' não encontrado." }
      }
    }
  }
  if ($kinds -contains 'gemini' -and -not $env:GEMINI_API_KEY -and
      -not (Test-Path (Join-Path $env:USERPROFILE '.gemini\oauth_creds.json'))) {
    Write-Warning 'Não achei o login do Gemini (~\.gemini\oauth_creds.json). Se o painel dele pedir login, entre com a conta Google (opção 1) e rode de novo.'
  }
  foreach ($p in $papeis) {
    $dir = $Agentes.$p.env.CLAUDE_CONFIG_DIR
    if ($dir) {
      $dir = [Environment]::ExpandEnvironmentVariables($dir)
      if (-not (Test-Path (Join-Path $dir '.credentials.json'))) {
        $falhas += "Claude do $p sem login em ${dir}: rode `$env:CLAUDE_CONFIG_DIR='$dir'; claude e faça /login."
      }
    }
  }
  if ($falhas.Count -gt 0) { throw ("Antes de rodar, resolva:`n - " + ($falhas -join "`n - ")) }
}

# ---------------------------------------------------------------- herdr: workspace, aba e painéis
function Get-WorkspaceId {
  $lista = (Invoke-Herdr workspace list).result.workspaces
  $ws = @($lista | Where-Object { $_.label -eq $Workspace }) | Select-Object -First 1
  if ($ws) { return $ws.workspace_id }
  Write-Etapa "Criando o workspace '$Workspace' no herdr"
  $novo = Invoke-Herdr workspace create --cwd $Repo --label $Workspace --no-focus
  return $novo.result.workspace.workspace_id
}

# Fecha abas de rodadas anteriores (label "rodada ...") deste workspace que não têm agente trabalhando.
function Close-RodadasAntigas($wsId) {
  # se outra rodada está em andamento (outro rodar-fluxo.ps1 vivo), não fecha nada
  $outras = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='pwsh.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -match 'rodar-fluxo\.ps1' })
  if ($outras.Count -gt 0) { Write-Etapa 'Outra rodada em andamento: mantenho as abas antigas abertas.'; return }
  $tabs = (Invoke-Herdr tab list --workspace $wsId).result.tabs
  foreach ($t in @($tabs | Where-Object { $_.label -like 'rodada *' })) {
    if ($t.agent_status -in @('working', 'blocked')) {
      Write-Warning "A aba '$($t.label)' ($($t.tab_id)) ainda tem agente trabalhando; deixei aberta."
      continue
    }
    try { Invoke-Herdr tab close $t.tab_id | Out-Null; Write-Etapa "Fechei a aba antiga '$($t.label)'" } catch { }
  }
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

function New-Pane($de, $direcao, $papel) {
  $splitArgs = @('pane', 'split', $de, '--direction', $direcao, '--cwd', $Repo, '--no-focus') + (Get-EnvArgs $Agentes.$papel)
  return (Invoke-Herdr @splitArgs).result.pane.pane_id
}

function Get-NomeAgente($papel) { return "$papel-$Rodada" }

# Responde aos diálogos que aparecem na primeira vez que um agente abre nesta pasta.
function Resolve-DialogoInicial($papel, $pane) {
  $tela = ''
  try { $tela = (& herdr pane read $pane --source visible --lines 40 2>$null) -join "`n" } catch { }
  # painéis estreitos quebram as frases em várias linhas da caixa: junta tudo numa linha só
  $tela = ($tela -replace '[│╭╮╰╯─]', ' ') -replace '\s+', ' '
  Write-Verbose ("tela de $papel ($pane): " + $tela.Substring(0, [Math]::Min(400, $tela.Length)))
  if ($tela -match 'Yes, I trust this folder') {
    Write-Etapa "  $papel`: confiando na pasta do projeto (diálogo do Claude/Antigravity)"
    # Claude mostra "No, exit" primeiro; Antigravity já vem com o cursor em "Yes"
    if ($tela -notmatch '[>❯]\s*Yes, I trust this folder') {
      Invoke-Herdr pane send-keys $pane down | Out-Null; Start-Sleep -Milliseconds 400
    }
    Invoke-Herdr pane send-keys $pane enter | Out-Null
    return $true
  }
  if ($tela -match 'Do you trust the files in this folder|Trust parent folder|Don.t trust') {
    Write-Etapa "  $papel`: confiando na pasta do projeto (diálogo do Gemini)"
    Invoke-Herdr pane send-keys $pane enter | Out-Null
    return $true
  }
  if ($tela -match 'How would you like to authenticate|Sign in with Google|Use Gemini API Key|No authentication method selected|Please run /login|Select login method') {
    throw "$papel ($pane) está pedindo login. Faça o login nesse painel do herdr e rode de novo."
  }
  return $false
}

function Start-Agente($papel, $pane) {
  $a = $Agentes.$papel
  $nome = Get-NomeAgente $papel
  $argsStart = @('agent', 'start', $nome, '--kind', $a.kind, '--pane', $pane, '--timeout', '90000')
  if ($a.args -and @($a.args).Count -gt 0) { $argsStart += '--'; $argsStart += @($a.args) }
  try {
    Invoke-Herdr @argsStart | Out-Null
  } catch {
    $codigo = Get-CodigoErro $_
    # agent_not_ready = abriu mas parou num diálogo (confiar na pasta, login); tratado abaixo
    if ($codigo -ne 'agent_not_ready') { throw "Não consegui abrir o $papel ($($a.kind)) no painel $pane [$codigo]. $($_.Exception.Message)" }
  }
  # Diálogos da primeira abertura nesta pasta. O do Gemini aparece com o agente "idle",
  # por isso a tela é conferida sempre, não só quando o herdr diz "blocked".
  # O Gemini desenha os diálogos alguns segundos depois de abrir: só considera pronto depois
  # de duas leituras seguidas sem diálogo.
  $tentativas = 0
  $limpas = 0
  while ($true) {
    Start-Sleep -Seconds 3
    $respondeu = Resolve-DialogoInicial $papel $pane
    $estado = (Invoke-Herdr agent get $nome).result.agent.agent_status
    if (-not $respondeu -and $estado -in @('idle', 'done')) { $limpas++ } else { $limpas = 0 }
    if ($limpas -ge 2) { break }
    if ($tentativas -ge 8) { throw "$papel ($pane) não ficou pronto (estado: $estado). Veja o painel no herdr." }
    $tentativas++
    Start-Sleep -Seconds 3
  }
  Write-Etapa "  $papel pronto ($nome em $pane)"
}

function Send-Prompt($papel) {
  $a = $Agentes.$papel
  $temasTxt = $Temas -join ', '
  $texto = "Hoje é $Hoje. Modo: $Modo. Temas: $temasTxt. Pasta da rodada: pipeline/$Hoje/. " +
           "Leia herdr/prompts/00-regras-comuns.md e depois $($a.prompt) e execute a tarefa. " +
           "Grave a saída em pipeline/$Hoje/$($a.saida) e, por último, o marcador pipeline/$Hoje/$($a.saida).ok."
  Invoke-Herdr agent prompt (Get-NomeAgente $papel) $texto | Out-Null
}

function Wait-Agente($papel) {
  $nome = Get-NomeAgente $papel
  $saida = Join-Path $Pasta $Agentes.$papel.saida
  $ok = "$saida.ok"
  $limite = (Get-Date).AddMilliseconds($TimeoutMs)
  $avisouBloqueio = $false
  $paradoSemSaida = 0
  while (-not (Test-Path $ok)) {
    if ((Get-Date) -gt $limite) { throw "Tempo esgotado ($TimeoutMinutos min) esperando $papel ($nome)." }
    try { Invoke-Herdr agent wait $nome --timeout 60000 | Out-Null } catch {
      $codigo = Get-CodigoErro $_
      if ($codigo -eq 'agent_not_found') { throw "O agente $papel ($nome) fechou antes de terminar. Veja o painel no herdr." }
    }
    if (Test-Path $ok) { break }
    $estado = ''
    try { $estado = (Invoke-Herdr agent get $nome).result.agent.agent_status } catch { }
    switch ($estado) {
      'blocked' {
        if (-not $avisouBloqueio) {
          Write-Warning "$papel ($nome) está pedindo aprovação no herdr (aba 'rodada $Modo $Rodada'). Aprove lá; sigo esperando."
          $avisouBloqueio = $true
        }
        Start-Sleep -Seconds 15
      }
      { $_ -in @('idle', 'done') } {
        $avisouBloqueio = $false
        if (Test-Path $saida) {
          # gravou a saída mas esqueceu o marcador
          Write-Warning "$papel terminou sem gravar o .ok; sigo com $($Agentes.$papel.saida)."
          New-Item -ItemType File -Force -Path $ok | Out-Null
          break
        }
        $paradoSemSaida++
        if ($paradoSemSaida -ge 3) {
          throw "$papel ($nome) parou sem gravar pipeline/$Hoje/$($Agentes.$papel.saida). Veja o painel no herdr."
        }
        Start-Sleep -Seconds 20
      }
      default { $avisouBloqueio = $false; Start-Sleep -Seconds 5 }
    }
  }
  Write-Etapa "$papel terminou -> $($Agentes.$papel.saida)"
}

# ---------------------------------------------------------------- layout
$papeis = if ($Modo -eq 'noticias') { @('batedor', 'noticias') } else { @('batedor', 'pesquisador', 'curador', 'redator', 'designer') }
if ($SoChecar) { $papeis = @('batedor', 'pesquisador', 'curador', 'redator') }

Write-Etapa 'Conferindo herdr, agentes e logins'
Test-Requisitos $papeis
New-Item -ItemType Directory -Force -Path $Pasta | Out-Null

$wsId = Get-WorkspaceId
Close-RodadasAntigas $wsId
$rotulo = if ($SoChecar) { "rodada checagem $Rodada" } else { "rodada $Modo $Rodada" }
Write-Etapa "Abrindo a aba '$rotulo' no workspace '$Workspace' ($wsId)"
$tab = Invoke-Herdr tab create --workspace $wsId --cwd $Repo --label $rotulo --no-focus
$p1 = $tab.result.root_pane.pane_id
if ($Agentes.batedor.env -and @($Agentes.batedor.env.PSObject.Properties).Count -gt 0) {
  Write-Warning 'O env do batedor é ignorado (o painel raiz herda o ambiente do herdr).'
}

$Paineis = [ordered]@{ batedor = $p1 }
if ($papeis.Count -eq 2) {
  $Paineis[$papeis[1]] = New-Pane $p1 'right' $papeis[1]
} else {
  $Paineis['pesquisador'] = New-Pane $p1 'right' 'pesquisador'
  $Paineis['curador']     = New-Pane $p1 'down' 'curador'
  $Paineis['redator']     = New-Pane $Paineis['pesquisador'] 'down' 'redator'
  if ($papeis -contains 'designer') { $Paineis['designer'] = New-Pane $Paineis['redator'] 'right' 'designer' }
}
foreach ($n in $Paineis.Keys) { Invoke-Herdr pane rename $Paineis[$n] $n | Out-Null }
$Paineis.GetEnumerator() | ForEach-Object { Write-Etapa ("  {0,-12} {1}" -f $_.Key, $_.Value) }
Start-Sleep -Seconds 2   # deixa os shells dos painéis chegarem no prompt

foreach ($n in $Paineis.Keys) { Start-Agente $n $Paineis[$n] }

# marcadores .ok de rodadas anteriores do mesmo dia fariam o script pular etapas
if (-not $SoChecar) {
  foreach ($n in $Paineis.Keys) { Remove-Item (Join-Path $Pasta ($Agentes.$n.saida + '.ok')) -Force -ErrorAction SilentlyContinue }
}

if ($SoChecar) {
  Write-Etapa 'Todos os agentes abriram. Fechando a aba de checagem (nenhum prompt foi enviado).'
  foreach ($n in $Paineis.Keys) { try { Invoke-Herdr agent send-keys (Get-NomeAgente $n) ctrl+c | Out-Null } catch { } }
  Start-Sleep -Seconds 2
  Invoke-Herdr tab close $tab.result.tab.tab_id | Out-Null
  Write-Etapa 'Checagem OK.'
  return
}

if ($Modo -eq 'noticias') {
  Write-Etapa 'Etapa 1: batedor (Grok), últimas 24h'
  Send-Prompt 'batedor'
  Wait-Agente 'batedor'
  Write-Etapa 'Etapa 2: redator de notícias (Claude), 2 matérias'
  Send-Prompt 'noticias'
  Wait-Agente 'noticias'
} else {
  # ---------------------------------------------------------------- etapas 1 e 2 (paralelo)
  Write-Etapa 'Etapa 1+2: batedor (Grok) e pesquisador (Gemini) em paralelo'
  Send-Prompt 'batedor'
  Send-Prompt 'pesquisador'
  Wait-Agente 'batedor'
  Wait-Agente 'pesquisador'

  # ---------------------------------------------------------------- etapa 3
  Write-Etapa 'Etapa 3: curador (Claude i12)'
  Send-Prompt 'curador'
  Wait-Agente 'curador'

  # ---------------------------------------------------------------- etapa 4
  Write-Etapa 'Etapa 4: professor e redator (Claude)'
  Send-Prompt 'redator'
  Wait-Agente 'redator'

  # ---------------------------------------------------------------- etapa 5
  Write-Etapa 'Etapa 5: designer (Claude)'
  Send-Prompt 'designer'
  Wait-Agente 'designer'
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

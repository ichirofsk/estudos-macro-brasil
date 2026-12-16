<#
.SYNOPSIS
  Agenda a atualização semanal dos 4 dossiês no Agendador de Tarefas do Windows (sexta, 18:00).

.DESCRIPTION
  Cria a tarefa "CadernoMacro-Dossies", que roda o fluxo em modo dossie com todos os temas
  (juros, câmbio, inflação e fiscal). Publica sozinho se o editor-chefe aprovar.
  O computador precisa estar ligado, com sua sessão aberta e o herdr rodando no horário.
  Para remover:  Unregister-ScheduledTask -TaskName CadernoMacro-Dossies

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\herdr\scripts\agendar-dossies.ps1 -Dia Friday -Hora 18:00
#>
param(
  [string] $Hora = '18:00',
  [System.DayOfWeek] $Dia = 'Friday',
  [switch] $SemPublicar
)
$ErrorActionPreference = 'Stop'
$Script = Join-Path $PSScriptRoot 'rodar-fluxo.ps1'
$Repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$Pub = if ($SemPublicar) { '' } else { ' -Publicar' }
$Acao = New-ScheduledTaskAction -Execute 'powershell.exe' -WorkingDirectory $Repo `
  -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$Script`" -Modo dossie -Temas juros,cambio,inflacao,fiscal$Pub"
$Gatilho = New-ScheduledTaskTrigger -Weekly -DaysOfWeek $Dia -At $Hora
$Config = New-ScheduledTaskSettingsSet -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Hours 3)
Register-ScheduledTask -TaskName 'CadernoMacro-Dossies' -Action $Acao -Trigger $Gatilho -Settings $Config `
  -Description 'Atualização semanal dos dossiês do Caderno Macro Brasil via herdr' -Force | Out-Null
Write-Host "Tarefa agendada: toda $Dia às $Hora (dossiês: juros, câmbio, inflação, fiscal)." -ForegroundColor Green
Write-Host 'O servidor do herdr precisa estar rodando (abra o herdr uma vez após ligar o PC).'

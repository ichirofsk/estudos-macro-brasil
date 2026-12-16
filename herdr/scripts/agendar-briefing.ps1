<#
.SYNOPSIS
  Agenda o briefing semanal no Agendador de Tarefas do Windows (segunda-feira, 06:30).

.DESCRIPTION
  Cria a tarefa "CadernoMacro-Briefing", que abre o herdr e roda o fluxo em modo briefing com
  publicação automática. O computador precisa estar ligado e com sua sessão aberta no horário.
  Para remover:  Unregister-ScheduledTask -TaskName CadernoMacro-Briefing

.EXAMPLE
  .\herdr\scripts\agendar-briefing.ps1
  .\herdr\scripts\agendar-briefing.ps1 -Hora 07:00 -SemPublicar
#>
param(
  [string] $Hora = '06:30',
  [switch] $SemPublicar
)
$ErrorActionPreference = 'Stop'
$Script = Join-Path $PSScriptRoot 'rodar-fluxo.ps1'
$Shell = if (Get-Command pwsh -ErrorAction SilentlyContinue) { 'pwsh.exe' } else { 'powershell.exe' }
$Pub = if ($SemPublicar) { '' } else { ' -Publicar' }
$Acao = New-ScheduledTaskAction -Execute $Shell -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$Script`" -Modo briefing$Pub"
$Gatilho = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Monday -At $Hora
$Config = New-ScheduledTaskSettingsSet -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Hours 2)
Register-ScheduledTask -TaskName 'CadernoMacro-Briefing' -Action $Acao -Trigger $Gatilho -Settings $Config `
  -Description 'Briefing semanal do Caderno Macro Brasil via herdr' -Force | Out-Null
Write-Host "Tarefa agendada: toda segunda às $Hora." -ForegroundColor Green
Write-Host 'O servidor do herdr precisa estar rodando (abra o herdr uma vez após ligar o PC).'

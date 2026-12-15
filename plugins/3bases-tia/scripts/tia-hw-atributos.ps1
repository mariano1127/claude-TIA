<#
  Lista, en SOLO LECTURA, los equipos y módulos del proyecto abierto en TIA Portal V21, con sus canales
  y todos sus atributos (nombre, valor, si se pueden escribir y valores permitidos), usando la
  autodescripción de Openness (GetAttributeInfos).
  Sirve para saber qué propiedades de hardware se pueden cambiar por Openness (por ejemplo, el rango de los canales analógicos).
  Uso: powershell -ExecutionPolicy Bypass -File tia-hw-atributos.ps1 -ProjectPath "C:\...\Proyecto.ap21" [-Filtro "AI|AQ"] [-SoloEscribibles] [-Salida .\hw.txt]
  -Filtro: expresión regular sobre el nombre del módulo o del equipo. No cambia nada en el proyecto.
#>
param(
    [Parameter(Mandatory)][string]$ProjectPath,
    [string]$Filtro = '',
    [switch]$SoloEscribibles,
    [string]$Salida = ''
)
$ErrorActionPreference = 'Stop'
$apiDir = 'C:\Program Files\Siemens\Automation\Portal V21\PublicAPI\V21\net48'
[void][Reflection.Assembly]::LoadFrom((Join-Path $apiDir 'Siemens.Engineering.Base.dll'))
$lines = New-Object System.Collections.Generic.List[string]
function Out-Line($s) { $lines.Add($s); Write-Host $s }

function Format-Value($v) {
    if ($null -eq $v) { return '<null>' }
    if ($v -is [Array]) { return '[' + (($v | ForEach-Object { "$_" }) -join ', ') + ']' }
    return "$v"
}
function Show-Attributes($obj, [string]$indent) {
    $infos = $null
    try { $infos = ([Siemens.Engineering.IEngineeringObject]$obj).GetAttributeInfos() } catch { Out-Line "$indent(sin autodescripción: $($_.Exception.Message))"; return }
    foreach ($info in $infos) {
        $writable = ($info.AccessMode -band [Siemens.Engineering.EngineeringAttributeAccessMode]::Write) -ne 0
        if ($SoloEscribibles -and -not $writable) { continue }
        $val = '<no legible>'
        try { $val = Format-Value (([Siemens.Engineering.IEngineeringObject]$obj).GetAttribute($info.Name)) } catch { }
        $mode = if ($writable) { 'RW' } else { 'R ' }
        $sv = ''
        try { if ($info.SupportedValues -and @($info.SupportedValues).Count -gt 0) { $sv = '  permitidos: ' + ((@($info.SupportedValues) | ForEach-Object { "$_" }) -join ' | ') } } catch { }
        Out-Line ("{0}[{1}] {2} = {3}{4}" -f $indent, $mode, $info.Name, $val, $sv)
    }
}
function Show-Item($di, [string]$indent, [bool]$match) {
    $name = $di.Name
    $isMatch = $match -or (-not $Filtro) -or ($name -match $Filtro) -or ("$($di.TypeIdentifier)" -match $Filtro)
    if ($isMatch) {
        Out-Line "$indent== Módulo: $name  (slot $($di.PositionNumber), $($di.TypeIdentifier))"
        Show-Attributes $di "$indent   "
        foreach ($ch in $di.Channels) {
            Out-Line "$indent   -- Canal $($ch.Type) $($ch.IoType) $($ch.Number)"
            Show-Attributes $ch "$indent      "
        }
    }
    foreach ($sub in $di.DeviceItems) { Show-Item $sub "$indent  " $isMatch }
}

$proc = [Siemens.Engineering.TiaPortal]::GetProcesses() |
    Where-Object { $_.ProjectPath -and $_.ProjectPath.FullName -ieq $ProjectPath } | Select-Object -First 1
if (-not $proc) { throw "No hay un TIA Portal abierto con $ProjectPath." }
$portal = $proc.Attach()
try {
    $project = $portal.Projects | Where-Object { $_.Path.FullName -ieq $ProjectPath } | Select-Object -First 1
    $devs = @($project.Devices) + @($project.UngroupedDevicesGroup.Devices) + @($project.DeviceGroups | ForEach-Object { $_.Devices })
    foreach ($d in $devs) {
        if (-not $d) { continue }
        $devMatch = (-not $Filtro) -or ($d.Name -match $Filtro)
        Out-Line "##### Equipo: $($d.Name)  ($($d.TypeIdentifier))"
        foreach ($di in $d.DeviceItems) { Show-Item $di '' $devMatch }
    }
} finally { $portal.Dispose() }
if ($Salida) { $lines | Set-Content -Path $Salida -Encoding UTF8; Write-Host "[INFO] Guardado en $Salida" }

<#
  Crea una tabla de tags en un panel HMI Classic (Comfort/Advanced) a partir de tags del PLC, con DIRECCIÓN ABSOLUTA.
  Verificado el 2026-12-14 (TP700 Comfort + S7-1500, TIA V21):
    - Openness Classic no tiene Create para tags: se importan por XML (TagTables.Import).
    - El enlace simbólico al tag del PLC no se puede importar (ControllerTag da error; sin él, la Variable PLC queda vacía).
    - Un tag Bool con AddressAccessMode=Absolute y LogicalAddress=%M10.0 se importa y el panel compila.
  Límites: sirve para tags con dirección (I/Q/M) y DB de acceso estándar; no para DB optimizados.
  Tipos verificados (importan y el panel compila, 2026-12-14): Bool, Int, DInt (Coding Binary) y Real (SIN Coding: con Coding
  TIA rechaza el import, "Coding is not possible for used data type", y el error NonRecoverable cerró TIA). Word/DWord/Byte: sin verificar.
  Por defecto es VISTA PREVIA. Con -Aplicar importa (ImportOptions.None: si la tabla existe, TIA la rechaza). No guarda ni compila.
  Uso:
    powershell -ExecutionPolicy Bypass -File tia-hmi-classic-tags.ps1 -ProjectPath "C:\...\P.ap21" -Panel HMI_Comfort `
      -Plc PLC_1 -Conexion HMI_Connection_2 -Tabla Tags_PLC [-TablaPlc Tags_Cinta] [-Tags "A","B"] [-Ciclo "1 s"] [-Aplicar]
    Sin -Tags toma todos los tags con dirección de las tablas del PLC (o solo de -TablaPlc). El nombre HMI = nombre PLC.
#>
param(
    [Parameter(Mandatory)][string]$ProjectPath,
    [Parameter(Mandatory)][string]$Panel,
    [Parameter(Mandatory)][string]$Plc,
    [Parameter(Mandatory)][string]$Conexion,
    [Parameter(Mandatory)][string]$Tabla,
    [string]$TablaPlc = '',
    [string[]]$Tags = @(),
    [string]$Ciclo = '1 s',
    [string]$XmlSalida = '',
    [switch]$Aplicar
)
$ErrorActionPreference = 'Stop'
$apiDir = 'C:\Program Files\Siemens\Automation\Portal V21\PublicAPI\V21\net48'
foreach ($dll in 'Siemens.Engineering.Base.dll','Siemens.Engineering.Step7.dll','Siemens.Engineering.WinCC.dll') { [void][Reflection.Assembly]::LoadFrom((Join-Path $apiDir $dll)) }
function Get-Svc($obj, [type]$t) { $m = [Siemens.Engineering.IEngineeringServiceProvider].GetMethod('GetService'); $m.MakeGenericMethod($t).Invoke($obj, $null) }
function Get-AllItems($items) { foreach ($i in $items) { $i; Get-AllItems $i.DeviceItems } }
function Get-PlcTables($group) { foreach ($t in $group.TagTables) { $t }; foreach ($g in $group.Groups) { Get-PlcTables $g } }
function Esc([string]$s) { [Security.SecurityElement]::Escape($s) }
$Tags = @($Tags | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
# Longitud en bytes por tipo (Bool = 1, verificado en el export de TIA; el resto, no verificado).
$largo = @{ Bool = 1; Byte = 1; Int = 2; Word = 2; DInt = 4; DWord = 4; Real = 4 }

$proc = [Siemens.Engineering.TiaPortal]::GetProcesses() | Where-Object { $_.ProjectPath -and $_.ProjectPath.FullName -ieq $ProjectPath } | Select-Object -First 1
if (-not $proc) { throw "No hay un TIA Portal abierto con $ProjectPath." }
$portal = $proc.Attach()
try {
    $project = $portal.Projects | Where-Object { $_.Path.FullName -ieq $ProjectPath } | Select-Object -First 1
    $devs = @($project.Devices) + @($project.UngroupedDevicesGroup.Devices) + @($project.DeviceGroups | ForEach-Object { $_.Devices }) | Where-Object { $_ }

    # PLC
    $plcSw = $null
    foreach ($d in $devs) { foreach ($i in (Get-AllItems $d.DeviceItems)) { if ($i.Name -eq $Plc) { $sc = Get-Svc $i ([Siemens.Engineering.HW.Features.SoftwareContainer]); if ($sc -and $sc.Software -is [Siemens.Engineering.SW.PlcSoftware]) { $plcSw = $sc.Software } } } }
    if (-not $plcSw) { throw "No encontré el software del PLC '$Plc'." }
    $tablasPlc = @(Get-PlcTables $plcSw.TagTableGroup)
    if ($TablaPlc) { $tablasPlc = @($tablasPlc | Where-Object Name -eq $TablaPlc); if (-not $tablasPlc) { throw "No existe la tabla PLC '$TablaPlc'." } }
    $plcTags = foreach ($t in $tablasPlc) { foreach ($x in $t.Tags) { [pscustomobject]@{ Name = $x.Name; Tipo = $x.DataTypeName; Dir = $x.LogicalAddress; Tabla = $t.Name } } }
    if ($Tags) { $faltan = $Tags | Where-Object { $_ -notin @($plcTags.Name) }; if ($faltan) { throw "No existen en el PLC: $($faltan -join ', ')" }; $plcTags = @($plcTags | Where-Object { $_.Name -in $Tags }) }

    # Panel
    $dev = $devs | Where-Object Name -eq $Panel | Select-Object -First 1
    if (-not $dev) { throw "No existe el equipo '$Panel'." }
    $hmi = $null; $rtItem = $null
    foreach ($i in (Get-AllItems $dev.DeviceItems)) { $sc = Get-Svc $i ([Siemens.Engineering.HW.Features.SoftwareContainer]); if ($sc -and $sc.Software -is [Siemens.Engineering.Hmi.HmiTarget]) { $hmi = $sc.Software; $rtItem = $i; break } }
    if (-not $hmi) { throw "'$Panel' no es un panel Classic (no tiene HmiTarget)." }
    # Las conexiones integradas solo aparecen en CommunicationManagement del módulo de runtime (verificado 2026-12-14).
    $conns = @($hmi.Connections | ForEach-Object Name)
    $cm = Get-Svc $rtItem ([Siemens.Engineering.HW.Features.CommunicationManagement])
    if ($cm) { $conns += @($cm.Connections | ForEach-Object { $_.LocalConnectionName }) }
    $ciclos = @($hmi.Cycles | ForEach-Object Name)
    $tablas = @($hmi.TagFolder.TagTables | ForEach-Object Name)
    $existentes = @(foreach ($tt in $hmi.TagFolder.TagTables) { foreach ($x in $tt.Tags) { $x.Name } })

    # Clasificar
    $ok = @(); $saltados = @()
    foreach ($t in $plcTags) {
        if (-not $t.Dir) { $saltados += "$($t.Name): sin dirección (tag optimizado o de DB)"; continue }
        if (-not $largo.ContainsKey($t.Tipo)) { $saltados += "$($t.Name): tipo $($t.Tipo) no soportado por el script"; continue }
        if ($t.Name -in $existentes) { $saltados += "$($t.Name): ya existe un tag HMI con ese nombre"; continue }
        $ok += $t
    }

    Write-Host "[INFO] Panel: $Panel ($($hmi.Name))  conexiones: $($conns -join ', ')"
    Write-Host "[INFO] Tablas HMI existentes: $($tablas -join ', ')"
    $error1 = $false
    if ($conns -notcontains $Conexion) { Write-Host "[FAIL] La conexión '$Conexion' no existe en el panel."; $error1 = $true }
    if ($ciclos -notcontains $Ciclo) { Write-Host "[FAIL] El ciclo '$Ciclo' no existe en el panel."; $error1 = $true }
    if ($tablas -contains $Tabla) { Write-Host "[FAIL] Ya existe una tabla HMI '$Tabla'."; $error1 = $true }
    Write-Host "[INFO] Tags a crear en '$Tabla' ($($ok.Count)):"
    foreach ($t in $ok) { Write-Host ("       {0,-22} {1,-6} {2,-8} {3}" -f $t.Name, $t.Tipo, $t.Dir, $(if ($t.Tipo -notin 'Bool','Int','DInt','Real') { '(tipo no verificado)' } else { '' })) }
    foreach ($s in $saltados) { Write-Host "[SKIP] $s" }
    if (-not $ok) { Write-Host "[FAIL] No hay tags para crear."; $error1 = $true }
    if ($error1) { exit 3 }

    # XML (estructura tomada del export real de TIA V21)
    $sb = New-Object Text.StringBuilder
    [void]$sb.AppendLine('<?xml version="1.0" encoding="utf-8"?>')
    [void]$sb.AppendLine('<Document>')
    [void]$sb.AppendLine('  <Engineering version="V21" />')
    [void]$sb.AppendLine('  <Hmi.Tag.TagTable ID="0">')
    [void]$sb.AppendLine("    <AttributeList>`n      <Name>$(Esc $Tabla)</Name>`n    </AttributeList>")
    [void]$sb.AppendLine('    <ObjectList>')
    $id = 1
    foreach ($t in $ok) {
        [void]$sb.AppendLine(@"
      <Hmi.Tag.Tag ID="$id" CompositionName="Tags">
        <AttributeList>
          <AcquisitionTriggerMode>Visible</AcquisitionTriggerMode>
          <AddressAccessMode>Absolute</AddressAccessMode>
$(if ($t.Tipo -ne 'Real') { '          <Coding>Binary</Coding>' + "`n" })
          <ConfirmationType>None</ConfirmationType>
          <GmpRelevant>false</GmpRelevant>
          <JobNumber>0</JobNumber>
          <Length>$($largo[$t.Tipo])</Length>
          <LinearScaling>false</LinearScaling>
          <LogicalAddress>$(Esc $t.Dir)</LogicalAddress>
          <MandatoryCommenting>false</MandatoryCommenting>
          <Name>$(Esc $t.Name)</Name>
          <Persistency>false</Persistency>
          <QualityCode>false</QualityCode>
          <SubstituteValueUsage>None</SubstituteValueUsage>
          <Synchronization>false</Synchronization>
          <UpdateMode>ProjectWide</UpdateMode>
          <UseMultiplexing>false</UseMultiplexing>
        </AttributeList>
        <LinkList>
          <AcquisitionCycle TargetID="@OpenLink">
            <Name>$(Esc $Ciclo)</Name>
          </AcquisitionCycle>
          <Connection TargetID="@OpenLink">
            <Name>$(Esc $Conexion)</Name>
          </Connection>
          <DataType TargetID="@OpenLink">
            <Name>$(Esc $t.Tipo)</Name>
          </DataType>
          <HmiDataType TargetID="@OpenLink">
            <Name>$(Esc $t.Tipo)</Name>
          </HmiDataType>
        </LinkList>
      </Hmi.Tag.Tag>
"@.TrimEnd())
        $id++
    }
    [void]$sb.AppendLine('    </ObjectList>')
    [void]$sb.AppendLine('  </Hmi.Tag.TagTable>')
    [void]$sb.AppendLine('</Document>')
    if (-not $XmlSalida) { $XmlSalida = Join-Path $env:TEMP "hmi_tags_$Tabla.xml" }
    [IO.File]::WriteAllText($XmlSalida, $sb.ToString(), (New-Object Text.UTF8Encoding($false)))
    Write-Host "[INFO] XML generado: $XmlSalida"
    if (-not $Aplicar) { Write-Host "[PREVIEW] Ejecutar con -Aplicar para importar la tabla."; return }

    try { [void]$hmi.TagFolder.TagTables.Import((New-Object IO.FileInfo $XmlSalida), [Siemens.Engineering.ImportOptions]::None) }
    catch { $e = $_.Exception; while ($e) { Write-Host "[FAIL] $($e.GetType().Name): $($e.Message)"; $e = $e.InnerException }; exit 2 }
    $tt = $hmi.TagFolder.TagTables.Find($Tabla)
    Write-Host "[DONE] Tabla importada: $($tt.Name) con $(@($tt.Tags).Count) tags: $((@($tt.Tags) | ForEach-Object Name) -join ', ')"
} finally { $portal.Dispose() }

<#
  Revisión SOLO LECTURA de una copia de un archivo .zapXX.
  Abre una instancia nueva de TIA V21 sin interfaz (no toca el proyecto abierto del usuario),
  desarchiva con upgrade en una carpeta aislada, exporta inventario y bloques (SimaticML) y cierra sin guardar.
#>
param(
  [Parameter(Mandatory)][string]$Archive,
  [Parameter(Mandatory)][string]$ProjDir,
  [Parameter(Mandatory)][string]$OutDir
)
$ErrorActionPreference = 'Stop'
$apiDir = 'C:\Program Files\Siemens\Automation\Portal V21\PublicAPI\V21\net48'
foreach ($dll in 'Siemens.Engineering.Base.dll','Siemens.Engineering.Step7.dll') { [void][Reflection.Assembly]::LoadFrom((Join-Path $apiDir $dll)) }

function Get-Service2($obj, [type]$t) { $m=[Siemens.Engineering.IEngineeringServiceProvider].GetMethod('GetService'); $m.MakeGenericMethod($t).Invoke($obj,$null) }
$log = Join-Path $OutDir 'log.txt'
function W([string]$s) { $s | Tee-Object -FilePath $log -Append }

$tia = $null; $proj = $null
try {
  W "== Inicio $(Get-Date)"
  $tia = New-Object Siemens.Engineering.TiaPortal([Siemens.Engineering.TiaPortalMode]::WithoutUserInterface)
  W "TIA sin UI iniciado (PID $($tia.GetCurrentProcess().Id))"
  $proj = $tia.Projects.RetrieveWithUpgrade([IO.FileInfo]$Archive, [IO.DirectoryInfo]$ProjDir)
  W "Proyecto: $($proj.Name)  Autor: $($proj.Author)  Comentario: $($proj.Comment)"
  try { foreach ($h in $proj.HistoryEntries) { W ("  Historia: {0} {1}" -f $h.DateTime, $h.Text) } } catch {}

  $devCsv = @(); $blkCsv = @(); $tagCsv = @()
  $blkDir = Join-Path $OutDir 'blocks'; New-Item -ItemType Directory -Force $blkDir | Out-Null

  function Walk-Items($items, $dev) {
    foreach ($di in $items) {
      $script:devCsv += [pscustomobject]@{Device=$dev.Name; Item=$di.Name; TypeId=$di.TypeIdentifier; Position=$di.PositionNumber}
      $sc = Get-Service2 $di ([Siemens.Engineering.HW.Features.SoftwareContainer])
      if ($sc -and $sc.Software -is [Siemens.Engineering.SW.PlcSoftware]) { Export-Plc $sc.Software }
      Walk-Items $di.DeviceItems $dev
    }
  }

  function Export-Group($grp, [string]$path, [string]$sub, $plcName) {
    foreach ($b in $grp.Blocks) {
      $lang = try { $b.ProgrammingLanguage } catch { '' }
      $num  = try { $b.Number } catch { '' }
      $prot = try { $b.IsKnowHowProtected } catch { $false }
      $script:blkCsv += [pscustomobject]@{Plc=$plcName; Kind=$sub; Group=$path; Name=$b.Name; Type=$b.GetType().Name; Number=$num; Lang=$lang; Protected=$prot}
      if (-not $prot) {
        $f = Join-Path $blkDir ("{0}_{1}.xml" -f $sub, ($b.Name -replace '[\\/:*?"<>|]','_'))
        try { $b.Export([IO.FileInfo]$f, [Siemens.Engineering.ExportOptions]::WithDefaults) } catch { W "  No exportable $($b.Name): $($_.Exception.Message)" }
      }
    }
    foreach ($g in $grp.Groups) { Export-Group $g "$path/$($g.Name)" $sub $plcName }
  }

  function Export-Types($grp, [string]$path, $plcName) {
    foreach ($t in $grp.Types) {
      $script:blkCsv += [pscustomobject]@{Plc=$plcName; Kind='UDT'; Group=$path; Name=$t.Name; Type='PlcType'; Number=''; Lang=''; Protected=$false}
      $f = Join-Path $blkDir ("UDT_{0}.xml" -f ($t.Name -replace '[\\/:*?"<>|]','_'))
      try { $t.Export([IO.FileInfo]$f, [Siemens.Engineering.ExportOptions]::WithDefaults) } catch { W "  UDT no exportable $($t.Name): $($_.Exception.Message)" }
    }
    foreach ($g in $grp.Groups) { Export-Types $g "$path/$($g.Name)" $plcName }
  }

  function Export-Tags($grp, [string]$path, $plcName) {
    foreach ($tt in $grp.TagTables) {
      foreach ($t in $tt.Tags) {
        $cm = try { $t.Comment.Items | ForEach-Object { $_.Text } | Select-Object -First 1 } catch { '' }
        $script:tagCsv += [pscustomobject]@{Plc=$plcName; Table="$path/$($tt.Name)"; Name=$t.Name; Type=$t.DataTypeName; Address=$t.LogicalAddress; Comment=$cm}
      }
      foreach ($c in $tt.UserConstants) { $script:tagCsv += [pscustomobject]@{Plc=$plcName; Table="$path/$($tt.Name)"; Name=$c.Name; Type=$c.DataTypeName; Address="CONST=$($c.Value)"; Comment=''} }
    }
    foreach ($g in $grp.Groups) { Export-Tags $g "$path/$($g.Name)" $plcName }
  }

  function Export-Plc($plc) {
    W "PLC: $($plc.Name)"
    try {
      $cmp = Get-Service2 $plc ([Siemens.Engineering.Compiler.ICompilable])
      $r = $cmp.Compile()
      W "  Compilación (copia): $($r.State)  Errores=$($r.ErrorCount) Advertencias=$($r.WarningCount)"
    } catch { W "  Compile: $($_.Exception.Message)" }
    Export-Group $plc.BlockGroup '' 'BLK' $plc.Name
    Export-Types $plc.TypeGroup '' $plc.Name
    Export-Tags  $plc.TagTableGroup '' $plc.Name
  }

  foreach ($d in $proj.Devices) { W "Device: $($d.Name)  [$($d.TypeIdentifier)]"; Walk-Items $d.DeviceItems $d }
  foreach ($g in $proj.DeviceGroups) { foreach ($d in $g.Devices) { W "Device(grupo $($g.Name)): $($d.Name)"; Walk-Items $d.DeviceItems $d } }
  foreach ($d in $proj.UngroupedDevicesGroup.Devices) { W "Device(sin grupo): $($d.Name)"; Walk-Items $d.DeviceItems $d }

  try { foreach ($sn in $proj.Subnets) { W "Subred: $($sn.Name) [$($sn.TypeIdentifier)]" } } catch {}

  $devCsv | Export-Csv (Join-Path $OutDir 'devices.csv') -NoTypeInformation -Encoding UTF8
  $blkCsv | Export-Csv (Join-Path $OutDir 'blocks.csv')  -NoTypeInformation -Encoding UTF8
  $tagCsv | Export-Csv (Join-Path $OutDir 'tags.csv')    -NoTypeInformation -Encoding UTF8
  W "Resumen: $($devCsv.Count) items HW, $($blkCsv.Count) bloques/UDT, $($tagCsv.Count) tags"
}
catch { W "ERROR: $($_.Exception.GetType().Name): $($_.Exception.Message)" }
finally {
  if ($proj) { try { $proj.Close(); W 'Proyecto cerrado sin guardar' } catch { W "Close: $($_.Exception.Message)" } }
  if ($tia)  { try { $tia.Dispose(); W 'Instancia TIA cerrada' } catch {} }
  W "== Fin $(Get-Date)"
}

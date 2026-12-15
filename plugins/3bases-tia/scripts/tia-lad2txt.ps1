param([string]$Path, [string]$Out)
# Convierte un bloque KOP/FUP exportado (SimaticML) a texto booleano legible, segmento por segmento.
$ErrorActionPreference = 'Stop'
[xml]$x = Get-Content -LiteralPath $Path -Raw -Encoding UTF8
$sb = New-Object System.Text.StringBuilder
function W($s) { [void]$sb.AppendLine($s) }

$blk = $x.Document.SelectSingleNode("//*[starts-with(local-name(),'SW.Blocks.')]")
W ("=== " + $blk.LocalName + " " + $blk.AttributeList.Name + " #" + $blk.AttributeList.Number + " (" + $blk.AttributeList.ProgrammingLanguage + ")")

function Get-Text($node) {
  if (-not $node) { return '' }
  $t = $node.SelectNodes(".//*[local-name()='Text']") | Select-Object -First 1
  if ($t) { return $t.InnerText.Trim() } else { return '' }
}
function Op($a) {
  if (-not $a) { return '?' }
  $scope = $a.Scope
  $ln = $a.FirstChild
  switch ($ln.LocalName) {
    'Symbol' {
      $parts = @()
      foreach ($c in $ln.ChildNodes) {
        if ($c.LocalName -eq 'Component') {
          $n = $c.Name
          $idx = $c.SelectNodes("./*[local-name()='Access']")
          if ($idx.Count -gt 0) { $n += '[' + (($idx | ForEach-Object { Op $_ }) -join ',') + ']' }
          $parts += $n
        }
      }
      $s = ($parts -join '.')
      if ($scope -eq 'GlobalVariable') { return '"' + $s + '"' }
      return '#' + $s
    }
    'Constant' {
      $v = $ln.SelectSingleNode("./*[local-name()='ConstantValue']")
      if ($v) { return $v.InnerText }
      return $ln.Name
    }
    'Address' { return $ln.Area + $ln.BitOffset }
    default { return $scope + ':' + $ln.LocalName }
  }
}

$nets = $x.SelectNodes("//*[local-name()='SW.Blocks.CompileUnit']")
$n = 0
foreach ($cu in $nets) {
  $n++
  $title = ''; $comment = ''
  foreach ($mlt in $cu.SelectNodes(".//*[local-name()='MultilingualText']")) {
    if ($mlt.CompositionName -eq 'Title') { $title = Get-Text $mlt }
    if ($mlt.CompositionName -eq 'Comment') { $comment = Get-Text $mlt }
  }
  W ""
  W ("--- Seg " + $n + ": " + $title)
  if ($comment) { W ("    // " + ($comment -replace "`r?`n", ' / ')) }
  $flg = $cu.SelectSingleNode(".//*[local-name()='FlgNet']")
  if (-not $flg) {
    $st = $cu.SelectSingleNode(".//*[local-name()='StructuredText']")
    if ($st) {
      $txt = New-Object System.Text.StringBuilder
      foreach ($tk in $st.ChildNodes) {
        switch ($tk.LocalName) {
          'Token' { [void]$txt.Append($tk.Text) }
          'Blank' { $c = 1; if ($tk.Num) { $c = [int]$tk.Num }; [void]$txt.Append(' ' * $c) }
          'NewLine' { $c = 1; if ($tk.Num) { $c = [int]$tk.Num }; [void]$txt.Append("`n" * $c) }
          'Access' { [void]$txt.Append((Op $tk)) }
          'LineComment' { [void]$txt.Append('//' + $tk.InnerText) }
          'Comment' { [void]$txt.Append('(*' + $tk.InnerText + '*)') }
          default { }
        }
      }
      W $txt.ToString()
    }
    continue
  }
  # Indexar partes y accesos
  $acc = @{}; $parts = @{}
  foreach ($a in $flg.SelectNodes("./*[local-name()='Parts']/*[local-name()='Access']")) { $acc[$a.UId] = $a }
  foreach ($p in $flg.SelectNodes("./*[local-name()='Parts']/*[local-name()='Part' or local-name()='Call']")) { $parts[$p.UId] = $p }
  # Conexiones: clave "uid:pin" -> lista de fuentes
  $src = @{}      # destino -> fuentes (power flow)
  $opnd = @{}     # "uid:pin" -> texto operando (entrada)
  $outOp = @{}    # "uid:pin" -> operandos de salida
  foreach ($w in $flg.SelectNodes("./*[local-name()='Wires']/*[local-name()='Wire']")) {
    $cons = @($w.ChildNodes | Where-Object { $_.NodeType -eq 'Element' })
    if ($cons.Count -lt 2) { continue }
    $first = $cons[0]
    $rest = $cons[1..($cons.Count-1)]
    if ($first.LocalName -eq 'IdentCon') {
      $o = Op $acc[$first.UId]
      foreach ($r in $rest) { if ($r.LocalName -eq 'NameCon') { $opnd[$r.UId + ':' + $r.Name] = $o } }
    } elseif ($first.LocalName -eq 'Powerrail' -or $first.LocalName -eq 'NameCon') {
      $s = if ($first.LocalName -eq 'Powerrail') { 'PR' } else { $first.UId + ':' + $first.Name }
      foreach ($r in $rest) {
        if ($r.LocalName -eq 'NameCon') {
          $k = $r.UId + ':' + $r.Name
          if (-not $src.ContainsKey($k)) { $src[$k] = New-Object System.Collections.ArrayList }
          [void]$src[$k].Add($s)
        } elseif ($r.LocalName -eq 'IdentCon') {
          if ($s -ne 'PR') {
            if (-not $outOp.ContainsKey($s)) { $outOp[$s] = New-Object System.Collections.ArrayList }
            [void]$outOp[$s].Add((Op $acc[$r.UId]))
          }
        }
      }
    }
  }
  $script:memo = @{}
  function PName($p) { if ($p.LocalName -eq 'Call') { $ci = $p.SelectSingleNode("./*[local-name()='CallInfo']"); return 'CALL ' + $ci.Name } else { return $p.Name } }
  function Neg($p, $pin) { return [bool]$p.SelectSingleNode("./*[local-name()='Negated' and @Name='$pin']") }
  function Ex($key) {
    if (-not $src.ContainsKey($key)) { return '0' }
    $alts = @($src[$key] | ForEach-Object { SrcEx $_ })
    if ($alts.Count -eq 1) { return $alts[0] }
    return '(' + ($alts -join ' OR ') + ')'
  }
  function AndJ($a, $b) { if ($a -eq '1') { return $b }; return "$a AND $b" }
  function SrcEx($s) {
    if ($s -eq 'PR') { return '1' }
    if ($script:memo.ContainsKey($s)) { return $script:memo[$s] }
    $uid, $pin = $s.Split(':')
    $p = $parts[$uid]; $nm = PName $p
    $r = switch -Regex ($nm) {
      '^Contact$' { $o = $opnd["$uid`:operand"]; if (Neg $p 'operand') { $o = "NOT $o" }; AndJ (Ex "$uid`:in") $o }
      '^(PContact|NContact)$' { $e = if ($nm -eq 'PContact') {'P'} else {'N'}; AndJ (Ex "$uid`:in") ("$e(" + $opnd["$uid`:operand"] + ')') }
      '^(P_TRIG|N_TRIG)$' { "$nm(" + (Ex "$uid`:CLK") + ')' }
      '^O$' { $ins = @(); foreach ($k in ($src.Keys | Where-Object { $_ -like "$uid`:in*" } | Sort-Object)) { $ins += (Ex $k) }; '(' + ($ins -join ' OR ') + ')' }
      '^A$' { $ins = @(); foreach ($k in ($src.Keys | Where-Object { $_ -like "$uid`:in*" } | Sort-Object)) { $ins += (Ex $k) }; '(' + ($ins -join ' AND ') + ')' }
      '^Not$' { 'NOT(' + (Ex "$uid`:in") + ')' }
      '^(Coil|SCoil|RCoil)$' { Ex "$uid`:in" }
      '^(Gt|Ge|Lt|Le|Eq|Ne)$' { $sym = @{Gt='>';Ge='>=';Lt='<';Le='<=';Eq='==';Ne='<>'}[$nm]; AndJ (Ex "$uid`:pre") ('(' + $opnd["$uid`:in1"] + " $sym " + $opnd["$uid`:in2"] + ')') }
      '^(TON|TOF|TP|TONR)$' { $inst = $p.SelectSingleNode(".//*[local-name()='Instance']"); $iname = if ($inst) { ($inst.SelectNodes(".//*[local-name()='Component']") | ForEach-Object { $_.Name }) -join '.' } else { "T$uid" }; "$nm[$iname](" + (Ex "$uid`:IN") + ", PT=" + $opnd["$uid`:PT"] + ").$pin" }
      default {
        if ($pin -eq 'eno') { AndJ (Ex "$uid`:en") "$nm.ok" } else { "$nm[$uid].$pin" }
      }
    }
    $script:memo[$s] = $r
    return $r
  }
  # Sumideros: bobinas, cajas y llamadas
  foreach ($uid in ($parts.Keys | Sort-Object { [int]$_ })) {
    $p = $parts[$uid]; $nm = PName $p
    switch -Regex ($nm) {
      '^Coil$' { $o = $opnd["$uid`:operand"]; if (Neg $p 'operand') { $o = "NOT $o" }; W ("    $o := " + (Ex "$uid`:in")) }
      '^SCoil$' { W ("    S " + $opnd["$uid`:operand"] + " IF " + (Ex "$uid`:in")) }
      '^RCoil$' { W ("    R " + $opnd["$uid`:operand"] + " IF " + (Ex "$uid`:in")) }
      '^(Contact|PContact|NContact|O|A|Not|Gt|Ge|Lt|Le|Eq|Ne)$' { }
      '^(TON|TOF|TP|TONR)$' {
        $q = $outOp["$uid`:Q"]; $et = $outOp["$uid`:ET"]
        if ($q -or $et) { W ("    " + (SrcEx "$uid`:Q") + "  -> Q=" + ($q -join ',') + " ET=" + ($et -join ',')) }
      }
      default {
        $pins = @()
        foreach ($k in ($opnd.Keys | Where-Object { $_ -like "$uid`:*" })) { $pins += ($k.Split(':')[1] + '=' + $opnd[$k]) }
        foreach ($k in ($src.Keys | Where-Object { $_ -like "$uid`:*" })) { $pn = $k.Split(':')[1]; $pins += ($pn + '=[' + (Ex $k) + ']') }
        foreach ($k in ($outOp.Keys | Where-Object { $_ -like "$uid`:*" })) { $pins += ($k.Split(':')[1] + '=>' + ($outOp[$k] -join ',')) }
        $extra = ''
        if ($p.LocalName -eq 'Call') {
          $inst = $p.SelectSingleNode(".//*[local-name()='Instance']")
          if ($inst) { $extra = ' DB=' + (($inst.SelectNodes(".//*[local-name()='Component']") | ForEach-Object { $_.Name }) -join '.') }
        }
        $isUsed = $false
        foreach ($k in $src.Values) { foreach ($v in $k) { if ($v -like "$uid`:*") { $isUsed = $true } } }
        W ("    BOX $nm$extra(" + ($pins -join '; ') + ')')
      }
    }
  }
}
if ($Out) { [IO.File]::WriteAllText($Out, $sb.ToString(), (New-Object System.Text.UTF8Encoding($true))) } else { $sb.ToString() }

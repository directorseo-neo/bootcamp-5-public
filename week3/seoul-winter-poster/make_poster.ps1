# Cold Ledger — 서울의 겨울밤 미술관 포스터 생성기
# SVG 를 직접 계산해 HTML 로 감싼 뒤, Edge headless 로 PNG(2400x3600)와 PDF 를 만든다.
$ErrorActionPreference = 'Stop'
$Here = $PSScriptRoot
$inv = [Globalization.CultureInfo]::InvariantCulture
function F([double]$v, [int]$d = 1) { return $v.ToString("F$d", $inv) }

# 재현 가능한 의사난수 (고정 시드)
$script:rng = New-Object Random 20261219


$Wd = 1200; $Ht = 1800; $M = 80
$BG = '#0b1020'; $INK = '#e8ecf4'; $AMB = '#f2c37b'; $DIM = '#19223b'; $LINE = '#2c3656'
$Horizon = 1040; $ColP = 13; $RowP = 18; $WinW = 8; $WinH = 12
$TowerX = 772

$sb = New-Object Text.StringBuilder
function A([string]$s) { [void]$sb.AppendLine($s) }

# ---------- 건물(창문 칸)의 배치 ----------
$cols = [int](($Wd - 2 * $M) / $ColP)          # 80 열
$top = @{}; $lit = New-Object Collections.ArrayList   # $top: 열마다 건물 꼭대기 y
$c = 0
while ($c -lt $cols) {
  $bw = 3 + [int]($script:rng.NextDouble() * 6)                          # 건물 폭 3~8 열
  if ($c + $bw -gt $cols) { $bw = $cols - $c }
  $x0 = $M + $c * $ColP
  $t = $c / $cols
  # 도심 두 봉우리 + 잔물결, 탑 주변(산)은 낮게
  $h = 8 + 20 * [Math]::Exp(-[Math]::Pow(($t - 0.30) / 0.11, 2)) + 26 * [Math]::Exp(-[Math]::Pow(($t - 0.86) / 0.07, 2)) + $script:rng.NextDouble() * 10
  $tx = ($TowerX - $x0) / $ColP
  if ($tx -gt -3 -and $tx -lt $bw + 3) { $h = 4 + $script:rng.NextDouble() * 4 }
  $rows = [int][Math]::Min(42, [Math]::Max(3, $h))
  for ($i = 0; $i -lt $bw; $i++) { $top[$c + $i] = $Horizon - $rows * $RowP }
  $p = 0.05 + $script:rng.NextDouble() * 0.16
  $litFloor = [int]($script:rng.NextDouble() * $rows)                    # 한 층 전체가 켜진 층
  for ($i = 0; $i -lt $bw; $i++) {
    for ($r = 0; $r -lt $rows; $r++) {
      $x = $x0 + $i * $ColP; $y = $Horizon - ($r + 1) * $RowP + ($RowP - $WinH)
      $on = ($script:rng.NextDouble() -lt $p) -or ($r -eq $litFloor -and ($script:rng.NextDouble() -lt 0.8))
      if ($on) { [void]$lit.Add(@($x, $y, (0.55 + $script:rng.NextDouble() * 0.45), $r)) }
      else { A ("<rect x='$x' y='$y' width='$WinW' height='$WinH' fill='$DIM'/>") }
    }
  }
  $c += $bw + $(if ($script:rng.NextDouble() -lt 0.55) { 1 } else { 0 })
}

$cityUnlit = $sb.ToString(); [void]$sb.Clear()
foreach ($w in $lit) { A ("<rect x='$($w[0])' y='$($w[1])' width='$WinW' height='$WinH' fill='$AMB' opacity='$(F $w[2] 2)'/>") }
$cityLit = $sb.ToString(); [void]$sb.Clear()

# ---------- 강: 잔물결 + 반사 + 다리 ----------
$RiverTop = 1060; $RiverBot = 1300
for ($y = $RiverTop + 4; $y -lt $RiverBot; $y += 7) {
  $x = $M
  while ($x -lt $Wd - $M) {
    $len = 20 + $script:rng.NextDouble() * 140; $gap = 8 + $script:rng.NextDouble() * 50
    $x2 = [Math]::Min($Wd - $M, $x + $len)
    $op = 0.18 + 0.5 * (1 - ($y - $RiverTop) / ($RiverBot - $RiverTop)) * $script:rng.NextDouble()
    A ("<line x1='$(F $x)' y1='$y' x2='$(F $x2)' y2='$y' stroke='$LINE' stroke-width='1' opacity='$(F $op 2)'/>")
    $x = $x2 + $gap
  }
}
foreach ($w in $lit) {
  if ($w[3] -gt 9) { continue }                  # 수면 가까운 창만 비친다
  $cx = $w[0] + $WinW / 2
  $d = ($Horizon - $w[1])                        # 수면에서의 거리
  $y = $RiverTop + 2 + $d * 0.55
  $n = 1 + [int]($script:rng.NextDouble() * 3)
  for ($k = 0; $k -lt $n; $k++) {
    if ($y -gt $RiverBot - 6) { break }
    $len = 3 + $script:rng.NextDouble() * 6
    $op = $w[2] * 0.42 * (1 - ($y - $RiverTop) / ($RiverBot - $RiverTop))
    A ("<line x1='$(F $cx)' y1='$(F $y)' x2='$(F $cx)' y2='$(F ($y + $len))' stroke='$AMB' stroke-width='$(F ($WinW * 0.5))' opacity='$(F $op 2)'/>")
    $y += $len + 3 + $script:rng.NextDouble() * 9
  }
}
$BridgeY = 1196
A ("<line x1='$M' y1='$BridgeY' x2='$($Wd - $M)' y2='$BridgeY' stroke='#4a5577' stroke-width='1.2'/>")
for ($x = $M + 52; $x -lt $Wd - $M; $x += 104) { A ("<line x1='$x' y1='$BridgeY' x2='$x' y2='$($BridgeY + 16)' stroke='#4a5577' stroke-width='1.2'/>") }
$lamps = 0
for ($x = $M + 13; $x -lt $Wd - $M; $x += 26) {
  A ("<circle cx='$x' cy='$($BridgeY - 3)' r='1.3' fill='$AMB' opacity='0.9'/>")
  A ("<line x1='$x' y1='$($BridgeY + 6)' x2='$x' y2='$($BridgeY + 16 + $script:rng.NextDouble() * 26)' stroke='$AMB' stroke-width='1' opacity='$(F (0.12 + $script:rng.NextDouble() * 0.2) 2)'/>")
  $lamps++
}
$river = $sb.ToString(); [void]$sb.Clear()

# ---------- 탑: 가는 선 하나와 점 하나 ----------
$TowerTop = 690
$tower = "<line x1='$TowerX' y1='$TowerTop' x2='$TowerX' y2='$Horizon' stroke='$INK' stroke-width='1' opacity='0.55'/>" +
  "<line x1='$($TowerX - 5)' y1='$($TowerTop + 48)' x2='$($TowerX + 5)' y2='$($TowerTop + 48)' stroke='$INK' stroke-width='1' opacity='0.55'/>" +
  "<circle cx='$TowerX' cy='$($TowerTop - 4)' r='2.2' fill='$AMB'/>"

# ---------- 눈 입자 ----------
$snowN = 880; $marked = @(); $flakes = 0
for ($i = 0; $i -lt $snowN; $i++) {
  $x = $M + $script:rng.NextDouble() * ($Wd - 2 * $M); $y = 190 + $script:rng.NextDouble() * ($RiverBot - 190)
  $rr = 0.5 + [Math]::Pow($script:rng.NextDouble(), 2.2) * 1.9
  A ("<circle cx='$(F $x)' cy='$(F $y)' r='$(F $rr 2)' fill='#ffffff' opacity='$(F (0.25 + $script:rng.NextDouble() * 0.7) 2)'/>")
  $flakes++
  if ($marked.Count -lt 7 -and $rr -gt 1.6 -and $x -gt 160 -and $x -lt 1040) {
    # 표시는 하늘에만: 원과 꼬리표가 걸치는 열들이 모두 건물보다 위여야 한다
    $ci = [int][Math]::Floor(($x - $M) / $ColP); $clear = $true
    for ($q = $ci - 2; $q -le $ci + 5; $q++) { $tq = if ($top.ContainsKey($q)) { $top[$q] } else { $Horizon }; if ($y -gt $tq - 30) { $clear = $false } }
    if ([Math]::Abs($x - $TowerX) -lt 70 -and $y -gt $TowerTop - 40) { $clear = $false }
    foreach ($o in $marked) { if ([Math]::Abs($o[0] - $x) -lt 120 -and [Math]::Abs($o[1] - $y) -lt 80) { $clear = $false } }
    if ($clear) { $marked += , @($x, $y) }
  }
}
$idx = 0
foreach ($mk in $marked) {
  $idx++
  A ("<circle cx='$(F $mk[0])' cy='$(F $mk[1])' r='9' fill='none' stroke='$INK' stroke-width='0.6' opacity='0.6'/>")
  A ("<line x1='$(F ($mk[0] + 9))' y1='$(F $mk[1])' x2='$(F ($mk[0] + 22))' y2='$(F $mk[1])' stroke='$INK' stroke-width='0.6' opacity='0.6'/>")
  A ("<text x='$(F ($mk[0] + 26))' y='$(F ($mk[1] + 3))' class='mono' font-size='9' fill='$INK' opacity='0.7'>s.$('{0:d2}' -f $idx)</text>")
}
$snow = $sb.ToString(); [void]$sb.Clear()

# ---------- 참조 기호: 눈금자, 십자 표시 ----------
for ($y = 200; $y -le $RiverBot; $y += 18) {
  $long = (($y - 200) % 90 -eq 0)
  A ("<line x1='$(if ($long) {44} else {50})' y1='$y' x2='58' y2='$y' stroke='$INK' stroke-width='0.6' opacity='$(if ($long) {'0.55'} else {'0.3'})'/>")
  if ((($y - 200) % 180) -eq 0 -and $y -le $Horizon) { A ("<text x='40' y='$($y + 3)' text-anchor='end' class='mono' font-size='8' fill='$INK' opacity='0.45'>$('{0:d4}' -f ($Horizon - $y))</text>") }
}
foreach ($pt in @(@(32, 32), @(($Wd - 32), 32), @(32, ($Ht - 32)), @(($Wd - 32), ($Ht - 32)))) {
  A ("<line x1='$($pt[0] - 8)' y1='$($pt[1])' x2='$($pt[0] + 8)' y2='$($pt[1])' stroke='$INK' stroke-width='0.6' opacity='0.5'/>")
  A ("<line x1='$($pt[0])' y1='$($pt[1] - 8)' x2='$($pt[0])' y2='$($pt[1] + 8)' stroke='$INK' stroke-width='0.6' opacity='0.5'/>")
  A ("<circle cx='$($pt[0])' cy='$($pt[1])' r='3.5' fill='none' stroke='$INK' stroke-width='0.6' opacity='0.5'/>")
}
$marks = $sb.ToString(); [void]$sb.Clear()

$litN = $lit.Count
$litStr = $litN.ToString('N0', $inv)

$svg = @"
<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 $Wd $Ht' width='$Wd' height='$Ht'>
<defs>
  <linearGradient id='sky' x1='0' y1='0' x2='0' y2='1'>
    <stop offset='0' stop-color='#080c18'/><stop offset='0.58' stop-color='#0e1528'/><stop offset='0.62' stop-color='#0b1020'/><stop offset='1' stop-color='#090d1a'/>
  </linearGradient>
  <style>
    .kr { font-family: 'Malgun Gothic Semilight','Malgun Gothic',sans-serif; font-weight: 300; }
    .lt { font-family: 'Segoe UI Light','Segoe UI',sans-serif; font-weight: 300; }
    .mono { font-family: Consolas, monospace; }
  </style>
</defs>
<rect width='$Wd' height='$Ht' fill='url(#sky)'/>

<!-- 머리 기록 -->
<text x='$M' y='112' class='mono' font-size='11' fill='$INK' opacity='0.6' letter-spacing='2'>OBSERVATION No. 0112 &#160;/&#160; 관측 기록</text>
<text x='$($Wd - $M)' y='112' text-anchor='end' class='mono' font-size='11' fill='$INK' opacity='0.6' letter-spacing='2'>37&#176;33&#8242;59&#8243;N &#160; 126&#176;58&#8242;41&#8243;E</text>
<line x1='$M' y1='132' x2='$($Wd - $M)' y2='132' stroke='$INK' stroke-width='0.6' opacity='0.35'/>

$marks
$tower
$cityUnlit
$cityLit
<line x1='$M' y1='$($Horizon + 6)' x2='$($Wd - $M)' y2='$($Horizon + 6)' stroke='$INK' stroke-width='0.6' opacity='0.3'/>
$river
$snow

<!-- 제목 -->
<text x='$($M - 6)' y='1508' class='kr' font-size='132' fill='$INK' letter-spacing='-3'>서울, 겨울밤</text>
<text x='$M' y='1560' class='lt' font-size='20' fill='$INK' opacity='0.72' letter-spacing='9'>SEOUL &#8212; A WINTER NOCTURNE</text>
<line x1='$M' y1='1604' x2='$($Wd - $M)' y2='1604' stroke='$INK' stroke-width='0.6' opacity='0.35'/>

<!-- 아래 기록 3단 -->
<text x='$M' y='1652' class='lt' font-size='24' fill='$INK' letter-spacing='1.5'>2026. 12. 19 &#8212; 2027. 02. 28</text>
<text x='$M' y='1688' class='kr' font-size='17' fill='$INK' opacity='0.7' letter-spacing='1'>밤빛 미술관 &#183; 제3전시실</text>

<rect x='520' y='1641' width='8' height='12' fill='$AMB'/>
<text x='540' y='1652' class='mono' font-size='12' fill='$INK' opacity='0.75' letter-spacing='1'>점등 창 LIT WINDOWS</text>
<text x='800' y='1652' text-anchor='end' class='mono' font-size='12' fill='$INK' opacity='0.75'>$litStr</text>
<circle cx='524' cy='1683' r='1.8' fill='#ffffff'/>
<text x='540' y='1688' class='mono' font-size='12' fill='$INK' opacity='0.75' letter-spacing='1'>강설 입자 SNOW</text>
<text x='800' y='1688' text-anchor='end' class='mono' font-size='12' fill='$INK' opacity='0.75'>$flakes</text>

<text x='$($Wd - $M)' y='1652' text-anchor='end' class='mono' font-size='12' fill='$INK' opacity='0.75' letter-spacing='1'>&#8722;9.4 &#176;C &#160;&#183;&#160; 02:14 KST</text>
<text x='$($Wd - $M)' y='1688' text-anchor='end' class='mono' font-size='12' fill='$INK' opacity='0.5' letter-spacing='1'>FIG. 12 &#8212; COLD LEDGER</text>
</svg>
"@

$html = "<!DOCTYPE html><html><head><meta charset='utf-8'><style>@page{size:${Wd}px ${Ht}px;margin:0}html,body{margin:0;padding:0;background:$BG}svg{display:block}</style></head><body>$svg</body></html>"

# Edge 는 한글 경로를 다루기 까다로우므로 TEMP 에서 렌더링 후 복사
$tmp = Join-Path $env:TEMP 'cold_ledger'; New-Item -ItemType Directory -Force $tmp | Out-Null
[IO.File]::WriteAllText("$tmp\poster.html", $html, (New-Object Text.UTF8Encoding($false)))
[IO.File]::WriteAllText((Join-Path $Here 'poster.svg'), $svg, (New-Object Text.UTF8Encoding($false)))
$edge = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
$url = 'file:///' + ($tmp -replace '\\', '/') + '/poster.html'
$common = @('--headless=new', '--disable-gpu', '--hide-scrollbars', '--no-first-run', "--user-data-dir=$tmp\profile")
& $edge @common "--window-size=$Wd,$Ht" '--force-device-scale-factor=2' "--screenshot=$tmp\poster.png" $url | Out-Null
& $edge @common '--no-pdf-header-footer' "--print-to-pdf=$tmp\poster.pdf" $url | Out-Null
Start-Sleep -Seconds 1
Copy-Item "$tmp\poster.png" (Join-Path $Here 'seoul-winter-night_poster.png') -Force
Copy-Item "$tmp\poster.pdf" (Join-Path $Here 'seoul-winter-night_poster.pdf') -Force
Write-Host "lit=$litN snow=$flakes lamps=$lamps marked=$($marked.Count)"

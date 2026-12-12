# 클립에 자막·로고를 입히고, 로고 아웃트로와 BGM 을 붙여 최종 영상(약 30초)을 만든다.
$ErrorActionPreference = 'Stop'
$ff = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter ffmpeg.exe | Select-Object -First 1 -ExpandProperty FullName
$Root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$Clips = Join-Path $Root 'clips'; $Assets = Join-Path $Root 'assets'; $Work = Join-Path $env:TEMP 'klami_work'   # ffmpeg 필터 스크립트는 한글 경로를 못 읽어 영문 경로에 둔다
New-Item -ItemType Directory -Force $Work | Out-Null
$utf8 = New-Object Text.UTF8Encoding($false)

$SERIF = 'C\:/Windows/Fonts/batang.ttc'
$SANS  = 'C\:/Windows/Fonts/malgun.ttf'
$SANSB = 'C\:/Windows/Fonts/malgunbd.ttf'

function Run-FF([string[]]$a) { & $ff -y -hide_banner -loglevel error @a; if ($LASTEXITCODE) { throw "ffmpeg 실패: $($a -join ' ')" } }

# 1) 공용 소스: 로고 심볼(상단 'ui' 부분만), 하단 어둡게 그라데이션
Run-FF @('-i', "$Assets\uni-logo.png", '-vf', 'crop=1074:960:0:0,scale=-1:110', "$Work\logo_mark.png")
Run-FF @('-f', 'lavfi', '-i', 'color=black:s=1080x1920,format=rgba', '-vf', "geq=r=0:g=0:b=0:a='if(lt(Y,950),0,min(150,(Y-950)*0.17))'", '-frames:v', '1', "$Work\grad.png")

# drawtext 한 줄 (st: 등장 시각, 0.6초 페이드인). 글자는 textfile 로 넘겨 이스케이프 문제를 피한다.
# (ffmpeg 필터는 한글이 든 경로를 못 읽으므로 자막 텍스트 파일은 영문 경로인 TEMP 에 둔다)
$TxtDir = Join-Path $env:TEMP 'klami_txt'; New-Item -ItemType Directory -Force $TxtDir | Out-Null
$script:tn = 0
function T([string]$text, [string]$font, [int]$size, [string]$color, [int]$y, [double]$st, [string]$extra = '') {
  $script:tn++
  $tf = Join-Path $TxtDir ("t{0:d2}.txt" -f $script:tn)
  [IO.File]::WriteAllText($tf, $text, $utf8)
  $tfe = ($tf -replace '\\', '/') -replace ':', '\:'
  $alpha = "if(lt(t,$st),0,min(1,(t-$st)/0.6))"
  return "drawtext=fontfile='$font':textfile='$tfe':fontsize=$($size):fontcolor=$($color):x=(w-text_w)/2:y=$($y):alpha='$alpha'$extra"
}
$SHD = ':shadowcolor=black@0.45:shadowx=0:shadowy=2'

$W = 'white'; $D = '0x2a2a33'; $G = '0x6b6b75'
$scenes = [ordered]@{
  'c1' = @{ grad = $true;  texts = @(
      (T '라미네이트,' $SANS 46 $W 1180 0.4 $SHD),
      (T '티 날까 봐' $SERIF 96 $W 1260 0.9 $SHD),
      (T '망설여지나요?' $SERIF 96 $W 1380 1.3 $SHD),
      (T 'AI로 제작된 이미지입니다' $SANS 26 'white@0.75' 1840 0 '')) }
  'c2' = @{ grad = $false; texts = @(
      (T 'P O I N T   0 1' $SERIF 34 'white@0.85' 1210 0.4 ''),
      (T '얇게, 더 얇게' $SERIF 92 $W 1270 0.8 ''),
      (T '치아 삭제량을 줄인 초극박 설계' $SANS 40 'white@0.8' 1400 1.3 '')) }
  'c3' = @{ grad = $false; texts = @(
      (T 'P O I N T   0 2' $SERIF 34 $G 1210 0.4 ''),
      (T '빛을 머금은 투명도' $SERIF 92 $D 1270 0.8 ''),
      (T '자연치의 층 구조를 닮은 레이어링' $SANS 40 $G 1400 1.3 '')) }
  'c4' = @{ grad = $false; texts = @(
      (T 'P O I N T   0 3' $SERIF 34 $G 1450 0.4 ''),
      (T '나만을 위한 1:1 수제작' $SERIF 88 $D 1510 0.8 ''),
      (T '모든 피스를 단독 주조로 정교하게' $SANS 40 $G 1635 1.3 '')) }
  'c5' = @{ grad = $true;  texts = @(
      (T '내 치아 위, 가장 얇은 아름다움을 입다' $SANS 42 'white@0.9' 1200 0.4 $SHD),
      (T '케이라미' $SERIF 128 $W 1265 0.9 $SHD),
      (T 'K - L A M I' $SERIF 36 'white@0.85' 1430 1.4 $SHD),
      (T 'AI로 제작된 이미지입니다' $SANS 26 'white@0.75' 1840 0 '')) }
}

foreach ($k in $scenes.Keys) {
  $s = $scenes[$k]
  $texts = $s.texts -join ','
  $chain = "[0:v]scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920,fps=30,trim=0:5,setpts=PTS-STARTPTS,format=yuv420p[v0];"
  if ($s.grad) { $chain += "[v0][2:v]overlay=0:0[v1];" } else { $chain += "[v0]null[v1];" }
  $chain += "[v1][1:v]overlay=W-w-50:60:format=auto[v2];[v2]$texts,format=yuv420p[out]"
  $fs = Join-Path $Work "$k.filter.txt"; [IO.File]::WriteAllText($fs, $chain, $utf8)
  Run-FF @('-i', "$Clips\$k.mp4", '-i', "$Work\logo_mark.png", '-loop', '1', '-i', "$Work\grad.png", '-/filter_complex', $fs, '-map', '[out]', '-an', '-t', '5', '-c:v', 'libx264', '-crf', '17', '-preset', 'medium', "$Work\$k.txt.mp4")
  Write-Host "scene $k ok"
}

# 2) 로고 아웃트로 (6초): 짙은 차콜 배경, 로고 페이드·살짝 확대, 병원명과 브랜드명
$logoH = 620
$outro = "[1:v]scale=-1:$logoH,format=rgba,fade=t=in:st=0.2:d=0.8:alpha=1[lg];" +
  "[0:v][lg]overlay=x=(W-w)/2:y=420[v1];" +
  "[v1]" + (@(
     (T '연산동 유앤아이치과병원' $SANSB 58 'white' 1150 1.0 ''),
     (T '케이라미 · K-LAMI 라미네이트' $SERIF 44 'white@0.8' 1250 1.5 '')
   ) -join ',') + ",format=yuv420p[out]"
$fs = Join-Path $Work 'outro.filter.txt'; [IO.File]::WriteAllText($fs, $outro, $utf8)
Run-FF @('-f', 'lavfi', '-i', 'color=c=0x26262b:s=1080x1920:r=30:d=6', '-loop', '1', '-t', '6', '-i', "$Assets\uni-logo.png", '-/filter_complex', $fs, '-map', '[out]', '-t', '6', '-c:v', 'libx264', '-crf', '17', "$Work\c6.txt.mp4")
Write-Host 'outro ok'

# 3) 크로스페이드로 이어 붙이기 (0.3초) + BGM (끝 1.5초 페이드아웃)
$fd = 0.3; $durs = @(5, 5, 5, 5, 5, 6)
$parts = @(); $off = 0; $prev = '[0:v]'
for ($i = 1; $i -lt 6; $i++) {
  $off += $durs[$i - 1] - $fd
  $lbl = if ($i -eq 5) { '[vout]' } else { "[x$i]" }
  $parts += "$prev[$($i):v]xfade=transition=fade:duration=$($fd):offset=$([Math]::Round($off,2))$lbl"
  $prev = "[x$i]"
}
$total = ($durs | Measure-Object -Sum).Sum - 5 * $fd
$fc = ($parts -join ';') + ";[6:a]atrim=0:$total,afade=t=in:d=0.5,afade=t=out:st=$($total-1.5):d=1.5,volume=0.8[aout]"
$fs = Join-Path $Work 'concat.filter.txt'; [IO.File]::WriteAllText($fs, $fc, $utf8)
$inputs = @(); foreach ($k in 'c1','c2','c3','c4','c5','c6') { $inputs += @('-i', "$Work\$k.txt.mp4") }
Run-FF ($inputs + @('-i', "$Assets\bgm.wav", '-/filter_complex', $fs, '-map', '[vout]', '-map', '[aout]', '-c:v', 'libx264', '-crf', '18', '-preset', 'slow', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '192k', '-movflags', '+faststart', (Join-Path $Root 'k-lami_laminate_30s.mp4')))
Write-Host "final ok ($total s)"

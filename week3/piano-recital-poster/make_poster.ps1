# 피아노 리사이틀 포스터 — 인물 스틸(still_v2.png)을 바탕으로 HTML 을 짜서 Edge headless 로 PNG/PDF 를 만든다.
# 공연·연주자·주최 정보는 모두 가상이다.
$ErrorActionPreference = 'Stop'
$Here = $PSScriptRoot
$Photo = Join-Path $Here 'still_v2.png'
$tmp = Join-Path $env:TEMP 'piano_poster'; New-Item -ItemType Directory -Force $tmp | Out-Null
Copy-Item $Photo "$tmp\still.png" -Force

$html = @'
<!DOCTYPE html>
<html lang="ko"><head><meta charset="utf-8">
<style>
  @page { size: 1200px 1800px; margin: 0 }
  * { margin: 0; padding: 0; box-sizing: border-box }
  html, body { width: 1200px; height: 1800px; background: #0b0c0f; overflow: hidden }
  .poster { position: relative; width: 1200px; height: 1800px; color: #ece7dd; font-family: 'Malgun Gothic', sans-serif }
  .photo { position: absolute; inset: 0 0 auto 0; height: 1380px;
           background: url('still.png') center 30% / cover no-repeat; filter: saturate(.9) contrast(1.04) }
  .shade { position: absolute; inset: 0;
           background:
             linear-gradient(180deg, rgba(11,12,15,.72) 0%, rgba(11,12,15,.15) 26%, rgba(11,12,15,0) 44%, rgba(11,12,15,.35) 62%, #0b0c0f 77%),
             radial-gradient(120% 70% at 50% 40%, rgba(0,0,0,0) 55%, rgba(0,0,0,.45) 100%) }
  .gold { color: #c9a46a }
  .serif { font-family: 'Batang', serif }
  .latin { font-family: Georgia, 'Times New Roman', serif }

  .top { position: absolute; top: 64px; left: 80px; right: 80px; display: flex; justify-content: space-between;
         font-family: Georgia, serif; font-size: 15px; letter-spacing: 6px; color: rgba(236,231,221,.82) }
  .top .rule { position: absolute; top: 34px; left: 0; right: 0; height: 1px; background: rgba(201,164,106,.55) }

  .title { position: absolute; top: 150px; left: 80px }
  .title .ko { font-family: 'Batang', serif; font-size: 118px; letter-spacing: 6px; line-height: 1; font-weight: 400 }
  .title .en { margin-top: 26px; font-family: Georgia, serif; font-style: italic; font-size: 34px; letter-spacing: 2px; color: #c9a46a }

  .name { position: absolute; top: 1120px; left: 80px; right: 80px; display: flex; align-items: flex-end; justify-content: space-between }
  .name .ko { font-family: 'Batang', serif; font-size: 64px; letter-spacing: 10px; line-height: 1 }
  .name .ko small { font-size: 30px; letter-spacing: 4px; margin-left: 18px; color: rgba(236,231,221,.85) }
  .name .en { font-family: Georgia, serif; font-size: 18px; letter-spacing: 7px; color: rgba(236,231,221,.75); text-align: right; line-height: 1.7 }

  .info { position: absolute; top: 1250px; left: 80px; right: 80px; border-top: 1px solid rgba(201,164,106,.6); padding-top: 34px;
          display: grid; grid-template-columns: 1.15fr 1fr; column-gap: 64px }
  .label { font-family: Georgia, serif; font-size: 13px; letter-spacing: 5px; color: #c9a46a; margin-bottom: 16px }
  .prog li { list-style: none; display: grid; grid-template-columns: 150px 1fr; font-size: 17px; line-height: 1.95; color: rgba(236,231,221,.9) }
  .prog li b { font-family: Georgia, serif; font-weight: 400; letter-spacing: 1px; color: #ece7dd }
  .prog li span { font-family: Georgia, serif; font-style: italic; color: rgba(236,231,221,.78) }
  .when .date { font-family: Georgia, serif; font-size: 44px; letter-spacing: 1px; line-height: 1.05 }
  .when .date em { font-style: normal; font-size: 22px; letter-spacing: 3px; color: #c9a46a; margin-left: 10px; vertical-align: 6px }
  .when .time { margin-top: 10px; font-size: 19px; letter-spacing: 1px; color: rgba(236,231,221,.88) }
  .when .venue { margin-top: 26px; font-family: 'Batang', serif; font-size: 30px; letter-spacing: 3px }
  .when .venue small { display: block; margin-top: 6px; font-family: 'Malgun Gothic', sans-serif; font-size: 15px; letter-spacing: 1px; color: rgba(236,231,221,.65) }
  .when .ticket { margin-top: 24px; font-size: 16px; line-height: 1.8; color: rgba(236,231,221,.82) }

  .foot { position: absolute; left: 80px; right: 80px; bottom: 60px; display: flex; justify-content: space-between; align-items: flex-end;
          border-top: 1px solid rgba(236,231,221,.16); padding-top: 18px; font-size: 13.5px; letter-spacing: .5px; color: rgba(236,231,221,.6) }
  .foot .mark { font-family: Georgia, serif; letter-spacing: 6px; font-size: 13px; color: rgba(201,164,106,.85) }
</style></head>
<body><div class="poster">
  <div class="photo"></div><div class="shade"></div>

  <div class="top"><span>PIANO RECITAL</span><span>2027 · WINTER</span><div class="rule"></div></div>

  <div class="title">
    <div class="ko">고요의 건반</div>
    <div class="en">The Quiet Keys</div>
  </div>

  <div class="name">
    <div class="ko">한서우<small>피아노 리사이틀</small></div>
    <div class="en">SEOWOO HAN<br>PIANO RECITAL</div>
  </div>

  <div class="info">
    <div>
      <div class="label">PROGRAM</div>
      <ul class="prog">
        <li><b>R. Schumann</b><span>Kinderszenen, Op. 15</span></li>
        <li><b>C. Debussy</b><span>Suite bergamasque — Clair de lune</span></li>
        <li><b>F. Chopin</b><span>Ballade No. 1 in G minor, Op. 23</span></li>
        <li><b>S. Rachmaninoff</b><span>Prelude in C-sharp minor, Op. 3 No. 2</span></li>
      </ul>
    </div>
    <div class="when">
      <div class="label">DATE &amp; VENUE</div>
      <div class="date">2027. 1. 23<em>SAT</em></div>
      <div class="time">오후 7시 30분 · 약 90분 (인터미션 포함)</div>
      <div class="venue">세종체임버홀<small>세종문화회관 · 서울 종로구 세종대로 175</small></div>
      <div class="ticket">R석 70,000원 · S석 50,000원 · A석 30,000원<br>8세 이상 입장 가능</div>
    </div>
  </div>

  <div class="foot">
    <span>주최·주관 밤빛아트 &nbsp;|&nbsp; 문의 02-000-0000</span>
    <span class="mark">THE QUIET KEYS</span>
  </div>
</div></body></html>
'@
[IO.File]::WriteAllText("$tmp\poster.html", $html, (New-Object Text.UTF8Encoding($false)))
[IO.File]::WriteAllText((Join-Path $Here 'poster.html'), $html.Replace("url('still.png')", "url('still_v2.png')"), (New-Object Text.UTF8Encoding($false)))

$edge = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
$url = 'file:///' + ($tmp -replace '\\', '/') + '/poster.html'
$common = @('--headless=new', '--disable-gpu', '--hide-scrollbars', '--no-first-run', "--user-data-dir=$tmp\profile")
& $edge @common '--window-size=1200,1800' '--force-device-scale-factor=2' "--screenshot=$tmp\poster.png" $url | Out-Null
& $edge @common '--no-pdf-header-footer' "--print-to-pdf=$tmp\poster.pdf" $url | Out-Null
Start-Sleep -Seconds 1
Copy-Item "$tmp\poster.png" (Join-Path $Here 'piano-recital_poster.png') -Force
Copy-Item "$tmp\poster.pdf" (Join-Path $Here 'piano-recital_poster.pdf') -Force
Write-Host 'poster ok'

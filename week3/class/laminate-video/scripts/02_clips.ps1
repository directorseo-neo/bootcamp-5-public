# 장면 이미지를 Kling v4 로 5초 클립으로 만든다 (1080p). 클립은 병렬로 제출한다.
. "$PSScriptRoot\fal.ps1"
$Img = Join-Path $PSScriptRoot '..\images'
$Out = Join-Path $PSScriptRoot '..\clips'
$urls = Get-Content (Join-Path $Img 'urls.json') -Raw | ConvertFrom-Json

$jobs = [ordered]@{
  'c1' = @($urls.s1_model,        'Subtle slow push-in. The woman gently turns her face toward the camera and her smile grows naturally, a few strands of hair move softly. Calm, elegant, photorealistic beauty commercial. Static studio background.')
  'c2' = @($urls.s2_thin,         'Slow cinematic macro orbit. The tweezers hold the veneer steady while it rotates very slightly, warm light glowing through its thin edge, soft haze drifting at the bottom. Luxury product commercial.')
  'c3' = @($urls.s3_clear,        'Very slow dolly-in toward the veneer. Soft window light shifts gently across it, making the translucent layers glow, reflection shimmering on the glossy surface. Calm and airy.')
  'c4' = @($urls.nb3_s4_handmade, 'Gentle slow zoom-in on the grid of four photos. Soft light and shadows drift slowly across each veneer. The grid layout stays fixed. Minimal, premium.')
  'c5' = @($urls.s5_closing,      'Subtle slow push-in. The woman keeps eye contact with the camera, smiles warmly and gives a soft natural laugh, hand resting near her chin. Elegant beauty commercial, static background.')
}

$submitted = @{}
foreach ($k in $jobs.Keys) {
  $body = @{ start_image_url = $jobs[$k][0]; prompt = $jobs[$k][1]; duration = 5; resolution = '1080p' } | ConvertTo-Json
  $submitted[$k] = Invoke-RestMethod -Method Post -Uri 'https://queue.fal.run/kling/v4/image-to-video' -Headers $script:FalHeaders `
    -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($body))
  Write-Host "submitted $k : $($submitted[$k].request_id)"
}

$pending = [Collections.ArrayList]@($submitted.Keys)
$start = Get-Date
while ($pending.Count -gt 0) {
  Start-Sleep -Seconds 10
  foreach ($k in @($pending)) {
    $st = Invoke-RestMethod -Uri $submitted[$k].status_url -Headers $script:FalHeaders
    if ($st.status -eq 'COMPLETED') {
      $r = Invoke-RestMethod -Uri $submitted[$k].response_url -Headers $script:FalHeaders
      Save-Url $r.video.url (Join-Path $Out "$k.mp4") | Out-Null
      Write-Host "done $k"
      $pending.Remove($k)
    }
  }
  if (((Get-Date) - $start).TotalMinutes -gt 25) { throw "시간 초과: $($pending -join ',')" }
}
Write-Host 'all clips done'

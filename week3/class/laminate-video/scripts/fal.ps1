# fal.ai 큐 API 호출 도우미. 키는 저장소 루트의 .env (FAL_KEY=...) 에서 읽는다.
$ErrorActionPreference = 'Stop'
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..')).Path
$envLine = Get-Content (Join-Path $RepoRoot '.env') | Where-Object { $_ -match '^FAL_KEY=' } | Select-Object -First 1
if (-not $envLine) { throw '.env 에 FAL_KEY 가 없습니다.' }
$script:FalHeaders = @{ Authorization = 'Key ' + ($envLine -replace '^FAL_KEY=', '').Trim() }

function Invoke-Fal {
    param([string]$Model, [hashtable]$Body, [int]$TimeoutSec = 900)
    $json = $Body | ConvertTo-Json -Depth 10
    $sub = Invoke-RestMethod -Method Post -Uri "https://queue.fal.run/$Model" -Headers $script:FalHeaders `
        -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($json))
    $start = Get-Date
    while ($true) {
        Start-Sleep -Seconds 4
        $st = Invoke-RestMethod -Uri $sub.status_url -Headers $script:FalHeaders
        if ($st.status -eq 'COMPLETED') { break }
        if (((Get-Date) - $start).TotalSeconds -gt $TimeoutSec) { throw "시간 초과: $Model ($($sub.request_id))" }
    }
    return Invoke-RestMethod -Uri $sub.response_url -Headers $script:FalHeaders
}

function Save-Url {
    param([string]$Url, [string]$Path)
    Invoke-WebRequest -Uri $Url -OutFile $Path -UseBasicParsing
    return $Path
}

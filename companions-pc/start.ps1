# 생각하는 동료들: AI와 게임을 함께 켠다. 처음 한 번만 AI 모델(약 2.5GB)을 내려받는다.
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$repo  = 'ai/qwen3'   # Docker Hub의 Qwen3-4B-Instruct-2507 (Q4_K_M)
$sha   = '3605803b982cb64aead44f6c1b2ae36e3acdb41d8e46c8a94c6533bc4c67e597'
$model = 'model.gguf'
$port  = 8080

if (-not (Get-Command llama-server -ErrorAction SilentlyContinue)) {
  Write-Host 'AI 실행 프로그램(llama.cpp)을 설치합니다...'
  winget install llama.cpp --accept-source-agreements --accept-package-agreements
  $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
  if (-not (Get-Command llama-server -ErrorAction SilentlyContinue)) { throw '설치가 끝났으면 이 창을 닫고 start.bat을 다시 실행하세요.' }
}
if (-not (Test-Path $model)) {
  Write-Host 'AI 모델을 내려받습니다 (약 2.5GB, 처음 한 번만)...'
  $curl = (Get-Command curl.exe, curl -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
  $token = (Invoke-RestMethod "https://auth.docker.io/token?service=registry.docker.io&scope=repository:${repo}:pull").token
  & $curl -fL -C - -H "Authorization: Bearer $token" -o "$model.part" "https://registry-1.docker.io/v2/$repo/blobs/sha256:$sha"
  if ($LASTEXITCODE -ne 0) { throw '다운로드가 끊겼습니다. 다시 실행하면 이어서 받습니다.' }
  if ((Get-FileHash "$model.part" -Algorithm SHA256).Hash -ne $sha) { Remove-Item "$model.part"; throw '받은 파일이 손상되어 지웠습니다. 다시 실행하세요.' }
  Move-Item "$model.part" $model
}
Write-Host 'AI를 켜는 중입니다. 게임하는 동안 이 창을 닫지 마세요.'
$server = Start-Process llama-server -ArgumentList "-m $model --host 127.0.0.1 --port $port --path game -c 8192 -np 1 --reasoning off" -NoNewWindow -PassThru
$ready = $false
foreach ($i in 1..120) {
  if ($server.HasExited) { throw "AI를 켜지 못했습니다. $port 포트를 다른 프로그램이 쓰고 있는지 확인하세요." }
  try { Invoke-RestMethod "http://127.0.0.1:$port/health" -TimeoutSec 2 | Out-Null; $ready = $true; break } catch { Start-Sleep 1 }
}
if (-not $ready) { Stop-Process $server.Id; throw 'AI가 2분 안에 켜지지 않았습니다.' }
if (-not $env:NO_BROWSER) { Start-Process "http://127.0.0.1:$port/index.html" }
Wait-Process -Id $server.Id

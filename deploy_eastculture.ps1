# ============================================
# 东方文旅站 一键部署脚本（本机 wrangler 直部署版）
# 用法: powershell -ExecutionPolicy Bypass -File deploy_eastculture.ps1 -Site travel|food
# 功能: 本机 wrangler 直接部署到 CF Pages（不依赖 GitHub / 不依赖远程服务器）
# 支持: travel（旅行站）/ food（美食站）
# 从本地当前目录部署，.gitignore 已排除 .py/.ps1/.wrangler 等源码文件
# ============================================
param([string]$Site = "travel")

$ErrorActionPreference = "Continue"

$sites = @{
    "travel" = @{ Src = "E:\网站源码\网站源码\东方旅游"; Proj = "eastculture-july"; Host = "travel.eastculture.top" }
    "food"   = @{ Src = "E:\网站源码\网站源码\中国美食";  Proj = "chinaculture";     Host = "food.eastculture.top" }
}
if (-not $sites.ContainsKey($Site)) { Write-Host "ERROR: site param must be travel or food" -ForegroundColor Red; exit 1 }
$cfg = $sites[$Site]
$SRC = $cfg.Src; $PROJ = $cfg.Proj; $SITE_HOST = $cfg.Host

Write-Host ("===== Deploy " + $Site + " (" + $SITE_HOST + ") -> " + $PROJ + " =====") -ForegroundColor Cyan

# 1. local wrangler deploy (bypasses GFW-blocked GitHub push / no remote server needed)
Write-Host "[1/3] Local wrangler deploy..." -ForegroundColor Yellow
$env:CLOUDFLARE_API_TOKEN = "[REDACTED_TOKEN]"
$env:CLOUDFLARE_ACCOUNT_ID = "9d1d9c36d0f3586acf70d4cc7693ba59"
Push-Location $SRC
wrangler.cmd pages deploy . --project-name=$PROJ --branch=main --commit-dirty 2>&1 | Out-String -Width 200
$ok = $LASTEXITCODE -eq 0
Pop-Location
if (-not $ok) { Write-Host ("ERROR: deploy failed, wrangler exit " + $LASTEXITCODE) -ForegroundColor Red; exit 1 }

# 2. verify online
Write-Host "[2/3] Verify online..." -ForegroundColor Yellow
Start-Sleep -Seconds 6
foreach ($p in @("/", "/sitemap.xml")) {
    try {
        $code = (Invoke-WebRequest -Uri ("https://" + $SITE_HOST + $p) -Headers @{ "User-Agent" = "Mozilla/5.0" } -TimeoutSec 15 -UseBasicParsing).StatusCode
        $mark = if ($code -match '200|308') { "OK" } else { "FAIL" }
        Write-Host ("  [" + $mark + "] " + $p + " -> " + $code)
    } catch { Write-Host ("  [ERR] " + $p + " -> " + $_.Exception.Message) }
}

# 3. IndexNow push (Bing indexing)
Write-Host "[3/3] IndexNow push..." -ForegroundColor Yellow
$inBody = @{ host=$SITE_HOST; key="4e16ee931dab4c6e8a12f4fd1e274ef0"; keyLocation=("https://" + $SITE_HOST + "/indexnow_key.txt"); urlList=@(("https://" + $SITE_HOST + "/"), ("https://" + $SITE_HOST + "/sitemap.xml")) } | ConvertTo-Json -Compress
try {
    Invoke-RestMethod -Uri "https://api.indexnow.org/indexnow" -Method Post -Body $inBody -ContentType "application/json; charset=utf-8" -TimeoutSec 30
    Write-Host "  IndexNow submitted to Bing"
} catch { Write-Host ("  IndexNow error: " + $_.Exception.Message) }

Write-Host ("===== DONE: https://" + $SITE_HOST + " =====") -ForegroundColor Green
Write-Host "Tip: hard refresh browser with Ctrl+F5"

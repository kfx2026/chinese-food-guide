# ============================================
# 东方文旅站 一键部署脚本
# 用法: 右键 -> 使用 PowerShell 运行（或 powershell -File 本文件）
# 功能: 打包本地源码 -> 上传服务器 -> wrangler 部署 -> 验证 -> IndexNow 推送
# 支持: travel（旅行站）/ food（美食站）
# ============================================
param([string]$Site = "travel")

$ErrorActionPreference = "Continue"
$key = "$env:USERPROFILE\.ssh\wentang_key"
$server = "kfx@111.229.125.85"
$port = "52222"

# 站点配置
$sites = @{
    "travel" = @{
        Src  = "E:\网站源码\网站源码\东方旅游"
        Proj = "eastculture-july"
        Host = "travel.eastculture.top"
        Zip  = "$env:TEMP\east_travel.zip"
    }
    "food" = @{
        Src  = "E:\网站源码\网站源码\中国美食"
        Proj = "chinaculture"
        Host = "food.eastculture.top"
        Zip  = "$env:TEMP\east_food.zip"
    }
}
if (-not $sites.ContainsKey($Site)) { Write-Host "❌ 站点参数错误: 用 travel 或 food" -ForegroundColor Red; exit 1 }
$cfg = $sites[$Site]
$SRC = $cfg.Src; $PROJ = $cfg.Proj; $SITE_HOST = $cfg.Host; $ZIP = $cfg.Zip

Write-Host "===== 部署 $Site ($SITE_HOST) → $PROJ =====" -ForegroundColor Cyan

# 1. 打包（python zipfile，排除 .git/.wrangler/backup/*.py/*.ps1）
Write-Host "[1/5] 打包本地源码..." -ForegroundColor Yellow
$pyCode = @'
import zipfile, os, sys
SRC, ZIP = sys.argv[1], sys.argv[2]
EXCL_DIRS = {'.git', '.wrangler', 'backup', '__pycache__', 'food-push'}
EXCL_EXT = {'.py', '.ps1', '.bak', '.tmp', '.md', '.log'}
n = 0
with zipfile.ZipFile(ZIP, 'w', zipfile.ZIP_DEFLATED) as z:
    for root, dirs, files in os.walk(SRC):
        dirs[:] = [d for d in dirs if d not in EXCL_DIRS]
        for f in files:
            if os.path.splitext(f)[1].lower() in EXCL_EXT: continue
            full = os.path.join(root, f)
            z.write(full, os.path.relpath(full, SRC)); n += 1
print(f'打包 {n} 个文件 -> {ZIP}')
'@
$pyFile = "$env:TEMP\pack_east.py"
$pyCode | Set-Content -Path $pyFile -Encoding UTF8
$py = "E:\联序智科\联序智科\medresearch-ai\backend\venv\Scripts\python.exe"
if (-not (Test-Path $py)) { $py = "python" }
& $py $pyFile $SRC $ZIP
if (-not (Test-Path $ZIP)) { Write-Host "❌ 打包失败" -ForegroundColor Red; exit 1 }

# 2. 上传 zip 到服务器
Write-Host "[2/5] 上传到服务器..." -ForegroundColor Yellow
& "C:\Windows\System32\OpenSSH\scp.exe" -i $key -P $port -o BatchMode=yes -o StrictHostKeyChecking=no $ZIP "${server}:/tmp/east_deploy.zip"
if ($LASTEXITCODE -ne 0) { Write-Host "❌ 上传失败" -ForegroundColor Red; exit 1 }

# 3. 服务器解压 + wrangler 部署
Write-Host "[3/5] wrangler 部署..." -ForegroundColor Yellow
$unpackPy = "import zipfile, os`nzipfile.ZipFile('/tmp/east_deploy.zip').extractall('/tmp/east_deploy')`nprint('解压完成', len(os.listdir('/tmp/east_deploy')), '项')"
$unpackFile = "$env:TEMP\unpack_east.py"
$unpackPy | Set-Content -Path $unpackFile -Encoding UTF8
& "C:\Windows\System32\OpenSSH\scp.exe" -i $key -P $port -o BatchMode=yes -o StrictHostKeyChecking=no $unpackFile "${server}:/tmp/unpack_east.py"
$remote = "sudo rm -rf /tmp/east_deploy; sudo mkdir -p /tmp/east_deploy; sudo python3 /tmp/unpack_east.py; sudo chown -R kfx:kfx /home/kfx/.wrangler 2>/dev/null; export CLOUDFLARE_API_TOKEN='[REDACTED_TOKEN]'; export CLOUDFLARE_ACCOUNT_ID='9d1d9c36d0f3586acf70d4cc7693ba59'; wrangler pages deploy /tmp/east_deploy --project-name=$PROJ --commit-dirty=true 2>&1 | grep -E 'Success|Deployment complete|https://[a-z0-9]+\.' | tail -3"
& "C:\Windows\System32\OpenSSH\ssh.exe" -i $key -p $port -o BatchMode=yes -o StrictHostKeyChecking=no -o ConnectTimeout=30 $server $remote
if ($LASTEXITCODE -ne 0) { Write-Host "⚠️ wrangler 输出可能有异常（继续验证）" -ForegroundColor Yellow }

# 4. 验证
Write-Host "[4/5] 验证线上..." -ForegroundColor Yellow
Start-Sleep -Seconds 8
if ($Site -eq "travel") {
    $chk = @("/", "/sitemap.xml", "/cities/beijing.html", "/cities/xian.html")
} else {
    $chk = @("/", "/sitemap.xml", "/provinces/sichuan.html", "/provinces/guangdong.html")
}
foreach ($p in $chk) {
    $code = & "C:\Windows\System32\OpenSSH\ssh.exe" -i $key -p $port -o BatchMode=yes -o StrictHostKeyChecking=no -o ConnectTimeout=15 $server "curl -s -m 10 -A 'Mozilla/5.0' -o /dev/null -w '%{http_code}' 'https://$SITE_HOST$p'"
    $mark = if ($code -match '200|308') { "✅" } else { "❌" }
    Write-Host "  $mark $p -> $code" -ForegroundColor White
}

# 5. IndexNow 推送
Write-Host "[5/5] IndexNow 推送（必应收录）..." -ForegroundColor Yellow
$inBody = @"
{
  "host": "$SITE_HOST",
  "key": "4e16ee931dab4c6e8a12f4fd1e274ef0",
  "keyLocation": "https://$SITE_HOST/indexnow_key.txt",
  "urlList": ["https://$SITE_HOST/", "https://$SITE_HOST/index.html", "https://$SITE_HOST/sitemap.xml"]
}
"@
$inFile = "$env:TEMP\in.json"
$inBody | Set-Content -Path $inFile -Encoding UTF8
try {
    $resp = Invoke-RestMethod -Uri "https://api.indexnow.org/indexnow" -Method Post -Body $inBody -ContentType "application/json; charset=utf-8" -TimeoutSec 30
    Write-Host "  ✅ IndexNow: 202（已提交必应）" -ForegroundColor Green
} catch {
    Write-Host "  ⚠️ IndexNow: $($_.Exception.Message)" -ForegroundColor Yellow
}

Write-Host "===== 部署完成：https://$SITE_HOST =====" -ForegroundColor Green
Write-Host "提示：浏览器请按 Ctrl+F5 强制刷新（绕过本地缓存）"

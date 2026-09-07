# ============================================================
# 东方文旅两站 自动部署监视器（watch_deploy.ps1）
# 功能：监视本地源码文件夹，改完内容保存后【自动】部署上线
# 用法：
#   普通运行（前台监视）：右键 -> 使用 PowerShell 运行
#   注册开机自启（推荐）：powershell -File watch_deploy.ps1 -Install
#   查看日志：type $env:TEMP\east_watch.log
# ============================================================
param([switch]$Install)

$ErrorActionPreference = "Continue"
$logFile = "$env:TEMP\east_watch.log"
$deployScript = Join-Path $PSScriptRoot "deploy_eastculture.ps1"

# 监视目录配置（路径 -> 站点参数）
$watchDirs = @(
    @{ Path = "E:\网站源码\网站源码\东方旅游"; Site = "travel" },
    @{ Path = "E:\网站源码\网站源码\中国美食"; Site = "food" }
)
$excludeDirs = @(".git", ".wrangler", "backup", "__pycache__", "node_modules")
$watchExts = @(".html", ".json", ".css", ".js", ".md", ".txt", ".xml", ".svg", ".jpg", ".png", ".webp", ".ico", ".gif")

function Write-Log($msg) {
    $line = "[{0}] {1}" -f (Get-Date -Format "HH:mm:ss"), $msg
    Add-Content -Path $logFile -Value $line -Encoding UTF8
    Write-Host $line -ForegroundColor $(if ($msg -match "✅|部署完成") { "Green" } elseif ($msg -match "❌|⚠") { "Yellow" } else { "Gray" })
}

function Get-Snapshot($basePath) {
    $snap = @{}
    $items = Get-ChildItem -Path $basePath -Recurse -File -ErrorAction SilentlyContinue | Where-Object {
        $rel = $_.FullName.Substring($basePath.Length).TrimStart("\")
        $skip = $false
        foreach ($ex in $excludeDirs) { if ($rel -match ("(^|\\)" + [regex]::Escape($ex) + "(\\)")) { $skip = $true; break } }
        if ($skip) { return $false }
        return ($watchExts -contains $_.Extension.ToLower())
    }
    foreach ($f in $items) {
        $snap[$f.FullName] = "$($f.LastWriteTime.Ticks)|$($f.Length)"
    }
    return $snap
}

# 开机自启注册
if ($Install) {
    $startup = [Environment]::GetFolderPath("Startup")
    $lnk = Join-Path $startup "东方文旅自动部署.lnk"
    $ws = New-Object -ComObject WScript.Shell
    $sc = $ws.CreateShortcut($lnk)
    $sc.TargetPath = "powershell.exe"
    $sc.Arguments = "-ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`""
    $sc.WorkingDirectory = $PSScriptRoot
    $sc.Save()
    Write-Log "✅ 已注册开机自启（$lnk）"
    Write-Log "下次开机后自动监视；现在先手动运行一次预览效果。"
    return
}

Write-Log "=============================================="
Write-Log "东方文旅自动部署监视器启动（Ctrl+C 停止）"
foreach ($d in $watchDirs) { Write-Log "  监视: $($d.Site) -> $($d.Path)" }
Write-Log "改完内容保存后，约 30 秒内自动部署上线"
Write-Log "=============================================="

# 初始快照
$snapshots = @{}
$deploying = @{}
foreach ($d in $watchDirs) {
    if (Test-Path $d.Path) {
        $snapshots[$d.Site] = Get-Snapshot $d.Path
        $deploying[$d.Site] = $false
    } else {
        Write-Log "⚠ 路径不存在: $($d.Path)"
    }
}

$lastDeploy = @{}
$loop = 0
while ($true) {
    Start-Sleep -Seconds 10
    $loop++
    foreach ($d in $watchDirs) {
        $site = $d.Site
        if (-not $snapshots.ContainsKey($site)) { continue }
        if ($deploying[$site]) { continue }  # 部署中跳过

        $cur = Get-Snapshot $d.Path
        $changed = $false
        # 新增/修改
        foreach ($k in $cur.Keys) {
            if (-not $snapshots[$site].ContainsKey($k) -or $snapshots[$site][$k] -ne $cur[$k]) {
                $changed = $true
                $name = $k.Substring($d.Path.Length).TrimStart("\")
                Write-Log "📝 [$site] 变化: $name"
            }
        }
        # 删除
        foreach ($k in $snapshots[$site].Keys) {
            if (-not $cur.ContainsKey($k)) {
                $changed = $true
                $name = $k.Substring($d.Path.Length).TrimStart("\")
                Write-Log "🗑 [$site] 删除: $name"
            }
        }
        $snapshots[$site] = $cur

        if ($changed) {
            # debounce：等 15 秒确保保存完成，再确认无新变化
            Write-Log "⏳ [$site] 检测到变化，等待保存完成（15秒）..."
            Start-Sleep -Seconds 15
            $cur2 = Get-Snapshot $d.Path
            $still = $false
            foreach ($k in $cur2.Keys) {
                if (-not $cur.ContainsKey($k) -or $cur[$k] -ne $cur2[$k]) { $still = $true; break }
            }
            $snapshots[$site] = $cur2
            if ($still) {
                Write-Log "⏳ [$site] 仍在变化，再等 15 秒..."
                Start-Sleep -Seconds 15
                $snapshots[$site] = Get-Snapshot $d.Path
            }

            # 触发部署（后台，不阻塞监视循环）
            $deploying[$site] = $true
            Write-Log "🚀 [$site] 开始自动部署..."
            $logOut = "$env:TEMP\east_deploy_$site.log"
            Start-Process powershell -ArgumentList "-ExecutionPolicy Bypass -File `"$deployScript`" -Site $site" -WindowStyle Hidden -RedirectStandardOutput $logOut -RedirectStandardError "$logOut.err" -NoNewWindow:$false
            # 等待部署完成（轮询部署日志里的"部署完成"或超时 180s）
            $wait = 0
            while ($wait -lt 180) {
                Start-Sleep -Seconds 5
                $wait += 5
                if (Test-Path $logOut) {
                    $tail = Get-Content $logOut -Raw -ErrorAction SilentlyContinue
                    if ($tail -match "部署完成|DONE") {
                        Write-Log "✅ [$site] 自动部署完成（见 $logOut）"
                        break
                    }
                    if ($tail -match "❌") { Write-Log "⚠ [$site] 部署可能有异常（见 $logOut）"; break }
                }
            }
            if ($wait -ge 180) { Write-Log "⚠ [$site] 部署超时（180s），查看 $logOut" }
            $deploying[$site] = $false
        }
    }
}

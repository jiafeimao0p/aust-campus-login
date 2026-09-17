# 计划任务管理（仅供 AutoLogin.py 内部调用，用户请用 管理.bat）
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet(
        "enable", "disable", "register", "status",
        "boot-register", "boot-unregister", "boot-status"
    )]
    [string]$Action
)

$ErrorActionPreference = "Stop"
$TaskName = "AUST-Campus-Login-Watchdog"
$BootTaskName = "AUST-Campus-Login-Boot"
$ProjectRoot = $PSScriptRoot
$AutoLoginPath = Join-Path $ProjectRoot "AutoLogin.py"

function Get-PythonwPath {
    # 优先项目自带虚拟环境（依赖版本固定），其次 PATH 上的 pythonw / python
    $venvPythonw = Join-Path $ProjectRoot ".venv\Scripts\pythonw.exe"
    if (Test-Path $venvPythonw) {
        return $venvPythonw
    }
    $pythonw = Get-Command pythonw -ErrorAction SilentlyContinue
    if ($pythonw) {
        return $pythonw.Source
    }
    $python = Get-Command python -ErrorAction SilentlyContinue
    if ($python) {
        return $python.Source
    }
    throw "未找到 pythonw 或 python"
}

function Get-CurrentUserId {
    return ([Security.Principal.WindowsIdentity]::GetCurrent()).Name
}

function Get-TaskInfo {
    param([string]$Name = $TaskName)
    $task = Get-ScheduledTask -TaskName $Name -ErrorAction SilentlyContinue
    if (-not $task) {
        return @{
            exists  = $false
            enabled = $false
            state   = "NotInstalled"
        }
    }
    $enabled = $task.State -eq "Ready"
    return @{
        exists  = $true
        enabled = $enabled
        state   = [string]$task.State
    }
}

function New-HiddenTaskSettings {
    return (New-ScheduledTaskSettingsSet `
            -AllowStartIfOnBatteries `
            -DontStopIfGoingOnBatteries `
            -StartWhenAvailable `
            -ExecutionTimeLimit (New-TimeSpan -Minutes 5) `
            -MultipleInstances IgnoreNew `
            -Hidden)
}

# ---------- 后台保活（每 5 分钟；由 config.yml 的 auto_keepalive 控制是否真的检测）----------

function Register-KeepaliveTask {
    if (-not (Test-Path $AutoLoginPath)) {
        throw "找不到 $AutoLoginPath"
    }

    $pythonw = Get-PythonwPath
    $arguments = "`"$AutoLoginPath`" --once --scheduled --quiet"

    $action = New-ScheduledTaskAction `
        -Execute $pythonw `
        -Argument $arguments `
        -WorkingDirectory $ProjectRoot

    $bootTrigger = New-ScheduledTaskTrigger -AtStartup
    $bootTrigger.Delay = "PT1M"

    $repeatTrigger = New-ScheduledTaskTrigger -Once -At (Get-Date) `
        -RepetitionInterval (New-TimeSpan -Minutes 5) `
        -RepetitionDuration (New-TimeSpan -Days 3650)

    $settings = New-ScheduledTaskSettingsSet `
        -AllowStartIfOnBatteries `
        -DontStopIfGoingOnBatteries `
        -StartWhenAvailable `
        -ExecutionTimeLimit (New-TimeSpan -Minutes 2) `
        -MultipleInstances IgnoreNew `
        -Hidden

    Register-ScheduledTask `
        -TaskName $TaskName `
        -Action $action `
        -Trigger @($bootTrigger, $repeatTrigger) `
        -Settings $settings `
        -Description "安理工校园网断线自动重连（每5分钟 + 开机1分钟后，无窗口）" `
        -Force | Out-Null
}

# ---------- 开机登录（只在开机/登录时跑一次，最多 2 次尝试，不循环）----------

function Register-BootTask {
    if (-not (Test-Path $AutoLoginPath)) {
        throw "找不到 $AutoLoginPath"
    }

    $pythonw = Get-PythonwPath
    $arguments = "`"$AutoLoginPath`" --boot --quiet"

    $action = New-ScheduledTaskAction `
        -Execute $pythonw `
        -Argument $arguments `
        -WorkingDirectory $ProjectRoot

    # 开机触发（会话已存在时有效）+ 登录触发（真正兜底），各延迟 30s 等网卡/DHCP 起来
    $startupTrigger = New-ScheduledTaskTrigger -AtStartup
    $startupTrigger.Delay = "PT30S"

    $logonTrigger = New-ScheduledTaskTrigger -AtLogOn -User (Get-CurrentUserId)
    $logonTrigger.Delay = "PT30S"

    # Interactive = 只在用户会话里跑（要能弹气泡）；Highest = 注册/卸载与后续可能用到的提权工具
    $principal = New-ScheduledTaskPrincipal `
        -UserId (Get-CurrentUserId) `
        -LogonType Interactive `
        -RunLevel Highest

    Register-ScheduledTask `
        -TaskName $BootTaskName `
        -Action $action `
        -Trigger @($startupTrigger, $logonTrigger) `
        -Principal $principal `
        -Settings (New-HiddenTaskSettings) `
        -Description "开机自动登录校园网：最多 2 次尝试（第 1 次失败隔 5s 再试），仍失败即放弃，不循环重试" `
        -Force | Out-Null
}

try {
    switch ($Action) {
        "status" {
            $info = Get-TaskInfo
            $boot = Get-TaskInfo -Name $BootTaskName
            $out = [ordered]@{
                exists  = $info.exists
                enabled = $info.enabled
                state   = $info.state
                boot    = [ordered]@{
                    exists  = $boot.exists
                    enabled = $boot.enabled
                    state   = $boot.state
                }
            }
            $out | ConvertTo-Json -Compress -Depth 5
            exit 0
        }
        "register" {
            Register-KeepaliveTask
            Write-Output "ok"
            exit 0
        }
        "enable" {
            # 始终重建：老任务可能指向已删除的脚本（如 静默运行.ps1），直接 Enable 会静默失败
            Register-KeepaliveTask
            Enable-ScheduledTask -TaskName $TaskName | Out-Null
            Write-Output "ok"
            exit 0
        }
        "disable" {
            $info = Get-TaskInfo
            if (-not $info.exists) {
                Write-Output "ok"
                exit 0
            }
            Disable-ScheduledTask -TaskName $TaskName | Out-Null
            Write-Output "ok"
            exit 0
        }
        "boot-register" {
            Register-BootTask
            Write-Output "ok"
            exit 0
        }
        "boot-unregister" {
            $info = Get-TaskInfo -Name $BootTaskName
            if (-not $info.exists) {
                Write-Output "ok"
                exit 0
            }
            Unregister-ScheduledTask -TaskName $BootTaskName -Confirm:$false
            Write-Output "ok"
            exit 0
        }
        "boot-status" {
            (Get-TaskInfo -Name $BootTaskName) | ConvertTo-Json -Compress
            exit 0
        }
    }
} catch {
    Write-Error $_.Exception.Message
    exit 1
}

#Requires -Version 5.1
# 桌面气泡通知（由 AutoLogin.py 的 notify() 在计划任务静默运行时调用）
# 任何失败都静默退出，绝不影响登录主流程。
param(
    [string]$Title = "校园网",
    [string]$Message = "",
    [ValidateSet("Info", "Warning", "Error")]
    [string]$Level = "Info",
    [int]$Seconds = 8
)

try {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    $icon = switch ($Level) {
        "Warning" { [System.Drawing.SystemIcons]::Warning }
        "Error" { [System.Drawing.SystemIcons]::Error }
        default { [System.Drawing.SystemIcons]::Information }
    }

    $tip = New-Object System.Windows.Forms.NotifyIcon
    $tip.Icon = $icon
    $tip.Visible = $true
    $tip.ShowBalloonTip($Seconds * 1000, $Title, $Message, [System.Windows.Forms.ToolTipIcon]::None)
    Start-Sleep -Seconds $Seconds
    $tip.Visible = $false
    $tip.Dispose()
} catch {
    # 静默失败：通知不是关键路径
}

exit 0

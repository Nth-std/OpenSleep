# OpenSleep for Windows
# Keeps the laptop awake even with the lid closed; UI language follows Windows (RU/EN/ES).
# Windows 10/11, no dependencies. Admin prompt (UAC) appears once per run - needed for powercfg.

$ErrorActionPreference = 'Stop'

# --- self-elevate: powercfg requires admin ---
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"{0}"' -f $PSCommandPath))
    exit
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# --- SetThreadExecutionState: blocks idle sleep while ON ---
$api = Add-Type -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint eFlags);' -Name 'Power' -Namespace 'Win32' -PassThru
$ES_ON  = [uint32]2147483649  # ES_CONTINUOUS | ES_SYSTEM_REQUIRED
$ES_OFF = [uint32]2147483648  # ES_CONTINUOUS (reset)

# --- localization ---
switch ($PSUICulture.TwoLetterISOLanguageName) {
    'ru' { $T = @{
        on = 'ВКЛЮЧИТЬ'; off = 'ВЫКЛЮЧИТЬ'; act = 'АКТИВНО'; inact = 'НЕАКТИВНО'
        hintOn  = 'С закрытой крышкой ноутбук продолжит работать, экран выключится'
        hintOff = 'Обычный режим: сон при закрытии крышки'
        warn    = 'Возможен нагрев - не оставляйте включённым в сумке'
        timer = 'Таймер'; min = 'мин'; custom = 'своё'; cancel = 'Отмена'
        err = 'Не удалось изменить настройки питания'
        lidNote = 'При выключении возвращается стандартное поведение (сон при закрытии крышки)'
    } }
    'es' { $T = @{
        on = 'ENCENDER'; off = 'APAGAR'; act = 'ACTIVO'; inact = 'INACTIVO'
        hintOn  = 'Tapa cerrada: sigue activo, pantalla apagada'
        hintOff = 'Modo normal: se suspende al cerrar la tapa'
        warn    = 'Se calienta: no lo dejes en un estuche o bolso'
        timer = 'Temporizador'; min = 'min'; custom = 'propio'; cancel = 'Cancelar'
        err = 'No se pudo cambiar la configuracion de energia'
        lidNote = 'Al apagar se restaura el comportamiento estandar (suspender al cerrar la tapa)'
    } }
    default { $T = @{
        on = 'TURN ON'; off = 'TURN OFF'; act = 'ACTIVE'; inact = 'INACTIVE'
        hintOn  = 'Lid closed: stays awake, display off'
        hintOff = 'Normal mode: sleeps when the lid closes'
        warn    = 'May get hot - do not run it in a bag'
        timer = 'Timer'; min = 'min'; custom = 'custom'; cancel = 'Cancel'
        err = 'Could not change power settings'
        lidNote = 'Turning off restores the default lid behaviour (sleep on close)'
    } }
}

# --- power state ---
$script:isOn = $false
function Set-LidDoNothing {
    # LIDACTION: 0 = do nothing
    powercfg /setacvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 0 | Out-Null
    powercfg /setdcvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 0 | Out-Null
    powercfg /setactive SCHEME_CURRENT | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'powercfg failed' }
}
function Restore-Lid {
    # 1 = sleep (Windows default for lid close, on AC and battery)
    powercfg /setacvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 1 | Out-Null
    powercfg /setdcvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 1 | Out-Null
    powercfg /setactive SCHEME_CURRENT | Out-Null
}
function Set-On {
    try {
        Set-LidDoNothing
        $api::SetThreadExecutionState($ES_ON) | Out-Null
        $script:isOn = $true
    } catch {
        [System.Windows.Forms.MessageBox]::Show($T.err, 'OpenSleep') | Out-Null
    }
    Update-Ui
}
function Set-Off {
    Restore-Lid
    $api::SetThreadExecutionState($ES_OFF) | Out-Null
    $script:isOn = $false
    Stop-Timer
    Update-Ui
}

# --- UI ---
$form = New-Object System.Windows.Forms.Form
$form.Text = 'OpenSleep'
$form.Size = New-Object System.Drawing.Size(360, 470)
$form.StartPosition = 'CenterScreen'
$form.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 34)
$form.ForeColor = [System.Drawing.Color]::White
$form.FormBorderStyle = 'FixedSingle'
$form.MaximizeBox = $false
$form.Topmost = $false

$moon = New-Object System.Windows.Forms.Label
$moon.Text = [char]0xD83C + [char]0xDF19   # crescent moon
$moon.Font = New-Object System.Drawing.Font('Segoe UI Emoji', 30)
$moon.AutoSize = $false
$moon.Size = New-Object System.Drawing.Size(340, 56)
$moon.Location = New-Object System.Drawing.Point(0, 8)
$moon.TextAlign = 'MiddleCenter'
$form.Controls.Add($moon)

$status = New-Object System.Windows.Forms.Label
$status.Text = $T.inact
$status.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
$status.ForeColor = [System.Drawing.Color]::Silver
$status.AutoSize = $false
$status.Size = New-Object System.Drawing.Size(340, 22)
$status.Location = New-Object System.Drawing.Point(0, 68)
$status.TextAlign = 'MiddleCenter'
$form.Controls.Add($status)

$btnToggle = New-Object System.Windows.Forms.Button
$btnToggle.Size = New-Object System.Drawing.Size(220, 50)
$btnToggle.Location = New-Object System.Drawing.Point(60, 98)
$btnToggle.FlatStyle = 'Flat'
$btnToggle.FlatAppearance.BorderSize = 0
$btnToggle.BackColor = [System.Drawing.Color]::FromArgb(46, 176, 110)
$btnToggle.ForeColor = [System.Drawing.Color]::White
$btnToggle.Font = New-Object System.Drawing.Font('Segoe UI', 12, [System.Drawing.FontStyle]::Bold)
$btnToggle.Cursor = 'Hand'
$form.Controls.Add($btnToggle)

$hint = New-Object System.Windows.Forms.Label
$hint.Text = $T.hintOff
$hint.Font = New-Object System.Drawing.Font('Segoe UI', 9)
$hint.ForeColor = [System.Drawing.Color]::Silver
$hint.AutoSize = $false
$hint.Size = New-Object System.Drawing.Size(330, 40)
$hint.Location = New-Object System.Drawing.Point(5, 156)
$hint.TextAlign = 'MiddleCenter'
$form.Controls.Add($hint)

$warnL = New-Object System.Windows.Forms.Label
$warnL.Text = $T.warn
$warnL.Font = New-Object System.Drawing.Font('Segoe UI', 8)
$warnL.ForeColor = [System.Drawing.Color]::Gray
$warnL.AutoSize = $false
$warnL.Size = New-Object System.Drawing.Size(330, 26)
$warnL.Location = New-Object System.Drawing.Point(5, 200)
$warnL.TextAlign = 'MiddleCenter'
$form.Controls.Add($warnL)

$lblTimer = New-Object System.Windows.Forms.Label
$lblTimer.Text = ('{0} ({1}):' -f $T.timer, $T.custom)
$lblTimer.Font = New-Object System.Drawing.Font('Segoe UI', 9)
$lblTimer.ForeColor = [System.Drawing.Color]::Silver
$lblTimer.AutoSize = $true
$lblTimer.Location = New-Object System.Drawing.Point(20, 244)
$form.Controls.Add($lblTimer)

$num = New-Object System.Windows.Forms.NumericUpDown
$num.Minimum = 1; $num.Maximum = 720; $num.Value = 20
$num.Size = New-Object System.Drawing.Size(56, 24)
$num.Location = New-Object System.Drawing.Point(170, 240)
$form.Controls.Add($num)

$lblMin = New-Object System.Windows.Forms.Label
$lblMin.Text = $T.min
$lblMin.Font = New-Object System.Drawing.Font('Segoe UI', 9)
$lblMin.ForeColor = [System.Drawing.Color]::Silver
$lblMin.AutoSize = $true
$lblMin.Location = New-Object System.Drawing.Point(230, 244)
$form.Controls.Add($lblMin)

function New-Chip([int]$minutes, [int]$x) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = [string]$minutes
    $b.Size = New-Object System.Drawing.Size(38, 26)
    $b.Location = New-Object System.Drawing.Point($x, 274)
    $b.FlatStyle = 'Flat'
    $b.FlatAppearance.BorderSize = 0
    $b.BackColor = [System.Drawing.Color]::FromArgb(45, 45, 52)
    $b.ForeColor = [System.Drawing.Color]::White
    $b.Cursor = 'Hand'
    $b.Add_Click({ Start-Timer $minutes }.GetNewClosure())
    $form.Controls.Add($b)
}
New-Chip 15 170
New-Chip 30 212
New-Chip 60 254

$lblCount = New-Object System.Windows.Forms.Label
$lblCount.Text = ''
$lblCount.Font = New-Object System.Drawing.Font('Consolas', 13, [System.Drawing.FontStyle]::Bold)
$lblCount.ForeColor = [System.Drawing.Color]::FromArgb(140, 130, 240)
$lblCount.AutoSize = $false
$lblCount.Size = New-Object System.Drawing.Size(220, 30)
$lblCount.Location = New-Object System.Drawing.Point(20, 310)
$lblCount.TextAlign = 'MiddleLeft'
$lblCount.Visible = $false
$form.Controls.Add($lblCount)

$btnCancel = New-Object System.Windows.Forms.Button
$btnCancel.Text = $T.cancel
$btnCancel.Size = New-Object System.Drawing.Size(90, 28)
$btnCancel.Location = New-Object System.Drawing.Point(250, 308)
$btnCancel.FlatStyle = 'Flat'
$btnCancel.FlatAppearance.BorderSize = 0
$btnCancel.BackColor = [System.Drawing.Color]::FromArgb(45, 45, 52)
$btnCancel.ForeColor = [System.Drawing.Color]::Silver
$btnCancel.Cursor = 'Hand'
$btnCancel.Visible = $false
$form.Controls.Add($btnCancel)

$btnStart = New-Object System.Windows.Forms.Button
$btnStart.Text = '{0} ({1} {2})' -f $T.timer, $num.Value, $T.min
$btnStart.Size = New-Object System.Drawing.Size(140, 30)
$btnStart.Location = New-Object System.Drawing.Point(20, 274)
$btnStart.FlatStyle = 'Flat'
$btnStart.FlatAppearance.BorderSize = 0
$btnStart.BackColor = [System.Drawing.Color]::FromArgb(140, 130, 240)
$btnStart.ForeColor = [System.Drawing.Color]::White
$btnStart.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
$btnStart.Cursor = 'Hand'
$form.Controls.Add($btnStart)

$note = New-Object System.Windows.Forms.Label
$note.Text = $T.lidNote
$note.Font = New-Object System.Drawing.Font('Segoe UI', 7.5)
$note.ForeColor = [System.Drawing.Color]::Gray
$note.AutoSize = $false
$note.Size = New-Object System.Drawing.Size(340, 24)
$note.Location = New-Object System.Drawing.Point(0, 350)
$note.TextAlign = 'MiddleCenter'
$form.Controls.Add($note)

# --- timer logic ---
$tmr = New-Object System.Windows.Forms.Timer
$tmr.Interval = 1000
$script:end = Get-Date
function Start-Timer([int]$minutes) {
    if (-not $script:isOn) { Set-On }
    if (-not $script:isOn) { return }   # включить не удалось
    $script:end = (Get-Date).AddMinutes($minutes)
    $lblCount.Visible = $true
    $btnCancel.Visible = $true
    $btnStart.Visible = $false
    $tmr.Start()
}
function Stop-Timer {
    $tmr.Stop()
    $lblCount.Visible = $false
    $lblCount.Text = ''
}
$tmr.Add_Tick({
    $rem = ($script:end - (Get-Date)).TotalSeconds
    if ($rem -le 0) {
        $tmr.Stop()
        Set-Off
        Start-Process rundll32.exe -ArgumentList 'powrprof.dll,SetSuspendState 0,1,0'
    } else {
        $ts = [TimeSpan]::FromSeconds([int]$rem)
        $lblCount.Text = ('{0} {1}:{2:D2}' -f $T.timer, $ts.Minutes, $ts.Seconds)
    }
})
$btnStart.Add_Click({ Start-Timer [int]$num.Value })
$btnCancel.Add_Click({
    $tmr.Stop()
    $lblCount.Visible = $false
    $btnCancel.Visible = $false
    $btnStart.Visible = $true
})

function Update-Ui {
    if ($script:isOn) {
        $btnToggle.Text = $T.off
        $btnToggle.BackColor = [System.Drawing.Color]::FromArgb(214, 78, 58)
        $status.Text = $T.act
        $status.ForeColor = [System.Drawing.Color]::FromArgb(76, 217, 122)
        $hint.Text = $T.hintOn
    } else {
        $btnToggle.Text = $T.on
        $btnToggle.BackColor = [System.Drawing.Color]::FromArgb(46, 176, 110)
        $status.Text = $T.inact
        $status.ForeColor = [System.Drawing.Color]::Silver
        $hint.Text = $T.hintOff
        $lblCount.Visible = $false
        $btnCancel.Visible = $false
        $btnStart.Visible = $true
    }
}
$btnToggle.Add_Click({ if ($script:isOn) { Set-Off } else { Set-On } })
$form.Add_FormClosing({ param($s, $e) if ($script:isOn) { Restore-Lid; $api::SetThreadExecutionState($ES_OFF) | Out-Null } })

Update-Ui
[void]$form.ShowDialog()

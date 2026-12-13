[CmdletBinding()]
param(
    [string]$Godot = $env:GODOT_BIN,
    [string[]]$Test,
    [switch]$Import,
    [ValidateRange(5, 3600)][int]$TimeoutSeconds = 120
)

$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
if (-not $Godot) {
    $bundled = Join-Path (Split-Path -Parent $project) 'Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64.exe'
    if (Test-Path -LiteralPath $bundled -PathType Leaf) {
        $Godot = $bundled
    } else {
        $Godot = (Get-Command godot -CommandType Application).Source
    }
}
$Godot = (Get-Command $Godot -CommandType Application).Source

# An assertion in a SceneTree script can leave the engine running with exit code 0.
# Require the final marker as well as a clean log and exit status.
$cases = [ordered]@{
    test_save_recovery = 'SAVE_RECOVERY_OK'
    test_polygon_geometry = 'POLYGON_GEOMETRY_CHECK invalid=0'
    test_dismantle_game = 'DISMANTLE_TEST_OK'
    test_keeper_bag = 'KEEPER_BAG_OK'
    test_lighthouse_details = 'LIGHTHOUSE_DETAILS_OK'
    test_circuit_network = 'CIRCUIT_NETWORK_UI_OK'
    test_pipe_network = 'PIPE_NETWORK_UI_OK'
    test_gear_train = 'GEAR_TRAIN_UI_OK'
    test_optical_bench = 'OPTICAL_BENCH_OK'
    test_parallel_custom = 'PARALLEL_CUSTOM_SAVE_OK'
    test_parallel_order = 'PARALLEL_ORDER_OK'
    test_manual_record = 'MANUAL_RECORD_TEST_DONE failures=0'
    test_top_floor = 'TOP_FLOOR_TEST_DONE failures=0'
    test_gui_interaction = 'GUI_INTERACTION_TEST_DONE failures=0'
    test_top_save = 'TOP_SAVE_TEST_DONE failures=0'
    test_cinematic_video = 'CINEMATIC_FLOW_OK'
    verify_character_walk_frames = 'CHARACTER_ACTION_OK failure_front'
    verify_completion_systems = 'COMPLETION_SYSTEMS_OK'
    audit_repair_art = 'REPAIR_ART floor=7'
    smoke_test_game = 'SMOKE_TEST_OK'
}

if (-not $Test) { $Test = @($cases.Keys) }
foreach ($name in $Test) {
    if (-not $cases.Contains($name)) { throw "Unknown test: $name" }
}
$logDir = ".godot/test-logs/$([guid]::NewGuid().ToString('N'))"
$logRoot = Join-Path $project $logDir
$needsImport = -not (Test-Path -LiteralPath (Join-Path $project '.godot/imported'))
[IO.Directory]::CreateDirectory($logRoot) | Out-Null
Write-Output "Logs: $logRoot"

function Invoke-ProjectCheck([string]$Name, [string]$Arguments, [string]$Marker, [int]$Limit) {
    $log = "$logDir/$Name.log"
    $options = @{
        FilePath = $Godot
        WorkingDirectory = $project
        ArgumentList = "--headless --path . --log-file $log $Arguments"
        PassThru = $true
    }
    if ($env:OS -eq 'Windows_NT') { $options.WindowStyle = 'Hidden' }
    $process = Start-Process @options
    try {
        if (-not $process.WaitForExit($Limit * 1000)) {
            $process.Kill()
            $process.WaitForExit()
            throw "$Name timed out after $Limit seconds"
        }
        $lines = Get-Content -LiteralPath (Join-Path $project $log) -Encoding UTF8
        $errors = @($lines | Where-Object { $_ -match '^(SCRIPT ERROR|ERROR|FAIL):' })
        # Windows hosts without a root certificate store report this at startup.
        $certificate = 'ERROR: Failed to read the root certificate store.'
        if ($errors -contains $certificate) {
            if (-not $script:certificateWarning) { Write-Warning $certificate }
            $script:certificateWarning = $true
            $errors = @($errors | Where-Object { $_ -ne $certificate })
        }
        if ($process.ExitCode -ne 0 -or $errors.Count -or ($Marker -and -not ($lines -match "^$([regex]::Escape($Marker))($| )"))) {
            $lines | Select-Object -Last 16 | Write-Host
            throw "$Name failed (exit $($process.ExitCode)). See $log"
        }
        Write-Output "PASS $Name"
    } finally {
        $process.Dispose()
    }
}

if ($Import -or $needsImport) {
    Invoke-ProjectCheck 'import' '--import' '' ([Math]::Max(600, $TimeoutSeconds))
}
foreach ($name in $Test) {
    Invoke-ProjectCheck $name "--script res://tools/$name.gd --quit-after 6000" $cases[$name] $TimeoutSeconds
}
Write-Output "Passed $($Test.Count) tests."

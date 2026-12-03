<#
.SYNOPSIS
    Runs every TF1140 test case on a target with the headless client and fails the
    build if any test failed, a test did not register, or the suite did not initialize.

.DESCRIPTION
    Prerequisite: the ExampleLibTests project is already activated on the target as
    its boot project (Autostart Boot Project on). This script does not build or
    activate; do that in an earlier pipeline step (for example with the TwinCAT
    Automation Interface).

    Written for TF1140 2.0.6 (TcTestClientCli 2.0.6). Run TcTestClientCli.exe --help
    on your installation for the full list of options.

    What the 2.0.6 client does, and how this script handles it:
    - The first <testcase> in the JUnit file is the suite initialization
      ("Successful Initialization of CurrentConfig"). It is checked, but not counted
      as a test.
    - A second instance of a test case type without its own Name attribute is
      refused at initialization ("Duplicate TestCase name") and does not run, while
      initialization still reports success. The script treats that message as a failure.
    - A timeout is reported as a <failure> with type TIMEOUTED_TEST.
    - Exit codes: 0 all passed, 2 suite initialization failed, 3 connection to the
      target failed, 4 invalid command-line arguments, 5 starting Tcp, 6 a test failed.

.EXAMPLE
    .\Run-Tf1140Tests.ps1 -ClientPath 'C:\Program Files (x86)\Beckhoff\TwinCAT\Functions\TF1140-TestFramework\TcTestClientCli\TcTestClientCli.exe' `
        -Target '127.0.0.1.1.1' -ResultFile "$env:BUILD_ARTIFACTSTAGINGDIRECTORY\tf1140.junit.xml" `
        -ExpectedTestCount 24
#>
[CmdletBinding()]
param(
    # Full path to TcTestClientCli.exe on the build agent.
    [Parameter(Mandatory)] [string] $ClientPath,

    # AMS Net ID of the runtime holding the activated test project.
    [Parameter(Mandatory)] [string] $Target,

    # Where to write the JUnit result. An HTML report is written next to it.
    [Parameter(Mandatory)] [string] $ResultFile,

    # How many test cases you expect, not counting the suite initialization entry.
    # Guards against tests silently not registering (an instance missing from MAIN,
    # a duplicate name, or MaxTestCaseCount too small). 0 = do not check.
    [int] $ExpectedTestCount = 0,

    # restart (default): back to Config mode after every test case. Full isolation; slowest.
    # stayInRun: stay in Run mode after a passing test case. Much faster; test cases
    #   then share state (globals and their own variables) until a test fails.
    # checkMemory: like restart, and reports router memory and allocation loss per test.
    [ValidateSet('restart', 'stayInRun', 'checkMemory')]
    [string] $Mode = 'restart',

    # Retries while waiting for TwinCAT to come up.
    [int] $StartupRetries = 10
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path $ClientPath)) {
    throw "TcTestClientCli.exe not found at '$ClientPath'."
}

$resultDir = Split-Path -Parent $ResultFile
if ($resultDir -and -not (Test-Path $resultDir)) {
    New-Item -ItemType Directory -Path $resultDir | Out-Null
}
if (Test-Path $ResultFile) { Remove-Item $ResultFile }
$htmlFile = [IO.Path]::ChangeExtension($ResultFile, '.html')

$arguments = @(
    '--target', $Target,
    '--save-results-as-junit', $ResultFile,
    '--save-results-as-html', $htmlFile,
    '--tc-startup-retries', $StartupRetries,
    '--mode', $Mode
)

Write-Host "Running: $ClientPath $($arguments -join ' ')"
# Keep the client's output for the duplicate-name check. Stderr must not stop the
# script under Windows PowerShell 5.1, so lower the error preference for this call.
$previous = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
$output = & $ClientPath @arguments 2>&1 | ForEach-Object { "$_" }
$clientExit = $LASTEXITCODE
$ErrorActionPreference = $previous
$output | ForEach-Object { Write-Host $_ }

$exitMeaning = @{ 0 = 'all test cases passed'; 2 = 'suite initialization failed'; 3 = 'connection to the target failed'
                  4 = 'invalid command-line arguments'; 5 = 'starting Tcp failed'; 6 = 'at least one test case failed' }
Write-Host ("TcTestClientCli exit code: {0} ({1})" -f $clientExit, $(if ($exitMeaning.ContainsKey($clientExit)) { $exitMeaning[$clientExit] } else { 'not documented' }))

if ($clientExit -in 2, 3, 4, 5) {
    Write-Error "TcTestClientCli could not run the tests: $($exitMeaning[$clientExit])."
    exit 1
}
if (-not (Test-Path $ResultFile)) {
    throw "No JUnit result was written to '$ResultFile'. Check the client output above."
}

[xml] $junit = Get-Content -Raw -Path $ResultFile
$all      = @($junit.SelectNodes('//testcase'))
$init     = @($all | Where-Object { $_.name -like '*Initialization of*' })
$cases    = @($all | Where-Object { $_.name -notlike '*Initialization of*' })
$failed   = @($cases | Where-Object { $_.SelectSingleNode('failure') })
$errored  = @($cases | Where-Object { $_.SelectSingleNode('error') })
$skipped  = @($cases | Where-Object { $_.SelectSingleNode('skipped') })
$duplicates = @($output | Where-Object { $_ -match 'Duplicate TestCase name' })

Write-Host ("Test cases: {0}  failed: {1}  errored: {2}  skipped: {3}" -f `
    $cases.Count, $failed.Count, $errored.Count, $skipped.Count)

foreach ($case in ($failed + $errored)) {
    $node = $case.SelectSingleNode('failure'); if (-not $node) { $node = $case.SelectSingleNode('error') }
    Write-Host "  FAILED: $($case.name) - $($node.message)"
}

$problems = @()
if ($init.Count -ne 1 -or $init[0].SelectSingleNode('failure') -or $init[0].SelectSingleNode('error')) {
    $problems += 'the suite did not report a successful initialization'
}
if ($duplicates.Count -gt 0) { $problems += "$($duplicates.Count) test case(s) refused as duplicate names (give each type its own Name attribute)" }
if ($failed.Count -gt 0)     { $problems += "$($failed.Count) failed" }
if ($errored.Count -gt 0)    { $problems += "$($errored.Count) errored" }
if ($skipped.Count -gt 0)    { $problems += "$($skipped.Count) not run" }
if ($ExpectedTestCount -gt 0 -and $cases.Count -ne $ExpectedTestCount) {
    $problems += "expected $ExpectedTestCount test cases but the result has $($cases.Count)"
}

if ($problems.Count -gt 0) {
    Write-Error ("TF1140 tests did not pass: " + ($problems -join '; '))
    exit 1
}
Write-Host 'All TF1140 test cases passed.'
exit 0

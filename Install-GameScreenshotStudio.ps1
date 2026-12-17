[CmdletBinding()]
param(
    [ValidateSet('Project', 'Global')]
    [string]$Scope = 'Project',
    [string]$ProjectPath = (Get-Location).Path,
    [switch]$Force,
    [switch]$InstallTools,
    [switch]$InstallChromium,
    [switch]$AddPlaywrightMcp
)

$ErrorActionPreference = 'Stop'
$source = Join-Path $PSScriptRoot 'game-screenshot-studio'
if (-not (Test-Path (Join-Path $source 'SKILL.md'))) {
    throw "Kit payload not found at $source. Extract the complete ZIP before running the installer."
}

if ($Scope -eq 'Global') {
    $root = Join-Path $env:USERPROFILE '.config\opencode\skills'
} else {
    if (-not (Test-Path $ProjectPath)) { throw "Project path does not exist: $ProjectPath" }
    $root = Join-Path (Resolve-Path $ProjectPath).Path '.opencode\skills'
}
$destination = Join-Path $root 'game-screenshot-studio'
New-Item -ItemType Directory -Force -Path $root | Out-Null

if (Test-Path $destination) {
    if (-not $Force) {
        throw "Skill already exists at $destination. Use -Force to replace it (the existing folder will be backed up)."
    }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $backup = "$destination.backup-$stamp"
    Move-Item -LiteralPath $destination -Destination $backup
    Write-Host "Existing skill backed up to $backup"
}
Copy-Item -Path $source -Destination $destination -Recurse
Write-Host "Installed Game Screenshot Studio skill to: $destination"

if ($AddPlaywrightMcp) {
    if ($Scope -eq 'Global') {
        $configCandidates = @(
            (Join-Path $env:USERPROFILE '.config\opencode\opencode.json'),
            (Join-Path $env:USERPROFILE '.config\opencode\opencode.jsonc')
        )
        $defaultConfig = Join-Path $env:USERPROFILE '.config\opencode\opencode.json'
    } else {
        $projectRoot = (Resolve-Path $ProjectPath).Path
        $configCandidates = @(
            (Join-Path $projectRoot 'opencode.json'),
            (Join-Path $projectRoot 'opencode.jsonc'),
            (Join-Path $projectRoot '.opencode\opencode.json'),
            (Join-Path $projectRoot '.opencode\opencode.jsonc')
        )
        $defaultConfig = Join-Path $projectRoot 'opencode.json'
    }
    $configPath = $configCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
    $server = [ordered]@{
        type = 'local'
        command = @('npx', '-y', '@playwright/mcp@latest')
        timeout = [ordered]@{ startup = 45000; catalog = 30000; execution = 120000 }
    }
    if (-not $configPath) {
        $configDir = Split-Path -Parent $defaultConfig
        New-Item -ItemType Directory -Force -Path $configDir | Out-Null
        $config = [ordered]@{
            '$schema' = 'https://opencode.ai/config.json'
            mcp = [ordered]@{ servers = [ordered]@{ playwright = $server } }
        }
        $config | ConvertTo-Json -Depth 30 | Set-Content -LiteralPath $defaultConfig -Encoding UTF8
        Write-Host "Created OpenCode config with Playwright MCP: $defaultConfig"
    } else {
        try {
            $config = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
            if (-not $config.mcp) { $config | Add-Member -MemberType NoteProperty -Name mcp -Value ([pscustomobject]@{}) }
            if (-not $config.mcp.servers) { $config.mcp | Add-Member -MemberType NoteProperty -Name servers -Value ([pscustomobject]@{}) }
            if ($config.mcp.servers.PSObject.Properties.Name -contains 'playwright') {
                Write-Warning "A Playwright MCP server already exists in $configPath. It was left unchanged."
            } else {
                $config.mcp.servers | Add-Member -MemberType NoteProperty -Name playwright -Value ([pscustomobject]$server)
                $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
                Copy-Item -LiteralPath $configPath -Destination "$configPath.backup-$stamp"
                $config | ConvertTo-Json -Depth 50 | Set-Content -LiteralPath $configPath -Encoding UTF8
                Write-Host "Added Playwright MCP to: $configPath"
            }
        } catch {
            Write-Warning "Could not safely merge this config (it may be JSONC with comments): $configPath"
            Write-Host "Merge the snippet from: $(Join-Path $destination 'references\playwright-mcp.jsonc')"
            Write-Host 'No existing config was overwritten.'
        }
    }
}

if ($InstallTools -or $InstallChromium) {
    $toolsDir = Join-Path $destination 'tools'
    if (-not (Get-Command npm -ErrorAction SilentlyContinue)) { throw 'Node.js 20+ and npm are required. Install Node.js, then rerun the installer.' }
    Push-Location $toolsDir
    try {
        if ($InstallTools) { npm install; if ($LASTEXITCODE -ne 0) { throw 'npm install failed.' } }
        if ($InstallChromium) {
            if (-not (Test-Path (Join-Path $toolsDir 'node_modules'))) { npm install; if ($LASTEXITCODE -ne 0) { throw 'npm install failed.' } }
            npx playwright install chromium
            if ($LASTEXITCODE -ne 0) { throw 'Playwright Chromium installation failed.' }
        }
    } finally { Pop-Location }
}

Write-Host ''
Write-Host 'Next:'
Write-Host '  1. Restart OpenCode (or reload the project).'
Write-Host '  2. Run /mcps and confirm Playwright is connected if MCP was configured.'
Write-Host '  3. In a game project, ask: @game-screenshot-studio inspect this game and prepare a capture plan.'
Write-Host "  Skill location: $destination"

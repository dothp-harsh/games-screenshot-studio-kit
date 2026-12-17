[CmdletBinding()]
param(
    [ValidateSet('Project', 'Global')]
    [string]$Scope = 'Project',
    [string]$ProjectPath = (Get-Location).Path,
    [switch]$Force,
    [switch]$Link,
    [switch]$InstallTools,
    [switch]$InstallChromium,
    [switch]$AddPlaywrightMcp
)

$ErrorActionPreference = 'Stop'
$source = Join-Path $PSScriptRoot 'game-screenshot-studio'
$commandSource = Join-Path $PSScriptRoot 'commands\game-screenshot.md'
if (-not (Test-Path (Join-Path $source 'SKILL.md'))) {
    throw "Kit payload not found at $source. Extract the complete ZIP before running the installer."
}
if (-not (Test-Path $commandSource)) {
    throw "Kit payload not found at $commandSource. Extract the complete ZIP before running the installer."
}
$kitRoot = [System.IO.Path]::GetFullPath($PSScriptRoot)

if ($Scope -eq 'Global') {
    $root = Join-Path $env:USERPROFILE '.config\opencode\skills'
    $commandRoot = Join-Path $env:USERPROFILE '.config\opencode\commands'
    $configCandidates = @(
        (Join-Path $env:USERPROFILE '.config\opencode\opencode.json'),
        (Join-Path $env:USERPROFILE '.config\opencode\opencode.jsonc')
    )
    $defaultConfig = Join-Path $env:USERPROFILE '.config\opencode\opencode.json'
} else {
    if (-not (Test-Path $ProjectPath)) { throw "Project path does not exist: $ProjectPath" }
    $projectRoot = (Resolve-Path $ProjectPath).Path
    $root = Join-Path $projectRoot '.opencode\skills'
    $commandRoot = Join-Path $projectRoot '.opencode\commands'
    $configCandidates = @(
        (Join-Path $projectRoot 'opencode.json'),
        (Join-Path $projectRoot 'opencode.jsonc'),
        (Join-Path $projectRoot '.opencode\opencode.json'),
        (Join-Path $projectRoot '.opencode\opencode.jsonc')
    )
    $defaultConfig = Join-Path $projectRoot 'opencode.json'
}
$destination = Join-Path $root 'game-screenshot-studio'
$commandDestination = Join-Path $commandRoot 'game-screenshot.md'
$toolsDir = if ($Link) { Join-Path $source 'tools' } else { Join-Path $destination 'tools' }
$integrationDoc = Join-Path $source 'references\opencode-integration.md'

function Resolve-ConfigPath {
    foreach ($candidate in $configCandidates) {
        if (Test-Path $candidate) { return $candidate }
    }
    return $null
}

# --- Skill install (copy mode) or skill-source registration (link mode) ---
if ($Link) {
    if (Test-Path $destination) {
        Write-Host "Note: a copied skill already exists at $destination. The linked source takes precedence by default; delete that folder manually if you want only the linked copy."
    }
    $configPath = Resolve-ConfigPath
    if (-not $configPath) {
        $configDir = Split-Path -Parent $defaultConfig
        New-Item -ItemType Directory -Force -Path $configDir | Out-Null
        $config = [ordered]@{
            '$schema' = 'https://opencode.ai/config.json'
            skills = @($kitRoot)
        }
        $config | ConvertTo-Json -Depth 30 | Set-Content -LiteralPath $defaultConfig -Encoding UTF8
        Write-Host "Created OpenCode config with linked skill source: $defaultConfig"
    } elseif ($configPath.EndsWith('.json')) {
        try {
            $config = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
            if (-not ($config.PSObject.Properties.Name -contains 'skills')) {
                $config | Add-Member -MemberType NoteProperty -Name skills -Value @($kitRoot)
                $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
                Copy-Item -LiteralPath $configPath -Destination "$configPath.backup-$stamp"
                $config | ConvertTo-Json -Depth 50 | Set-Content -LiteralPath $configPath -Encoding UTF8
                Write-Host "Registered skill source in: $configPath"
            } elseif (@($config.skills) -notcontains $kitRoot) {
                $config.skills = @($config.skills) + @($kitRoot)
                $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
                Copy-Item -LiteralPath $configPath -Destination "$configPath.backup-$stamp"
                $config | ConvertTo-Json -Depth 50 | Set-Content -LiteralPath $configPath -Encoding UTF8
                Write-Host "Registered skill source in: $configPath"
            } else {
                Write-Host "Skill source already registered; left unchanged: $configPath"
            }
        } catch {
            Write-Warning "Could not safely merge this config (it may be JSONC with comments): $configPath"
            Write-Host "Add this entry to the `"skills`" array manually: `"$kitRoot`""
            Write-Host "See $integrationDoc for details."
            Write-Host 'No existing config was overwritten.'
        }
    } else {
        Write-Host "Found JSONC config; did not alter it. Add this entry to the `"skills`" array in ${configPath}:"
        Write-Host "  `"$kitRoot`""
        Write-Host "See $integrationDoc for details."
    }
    Write-Host "Linked Game Screenshot Studio skill source: $kitRoot"
} else {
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
}

# --- Slash command install ---
if (Test-Path $commandDestination) {
    if ($Force) {
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        Move-Item -LiteralPath $commandDestination -Destination "$commandDestination.backup-$stamp"
        Copy-Item -LiteralPath $commandSource -Destination $commandDestination
        Write-Host "Replaced command at: $commandDestination"
    } else {
        Write-Host "Command already exists at $commandDestination; left unchanged (use -Force to replace)."
    }
} else {
    New-Item -ItemType Directory -Force -Path $commandRoot | Out-Null
    Copy-Item -LiteralPath $commandSource -Destination $commandDestination
    Write-Host "Installed /game-screenshot command to: $commandDestination"
}

# --- Optional Playwright MCP configuration ---
if ($AddPlaywrightMcp) {
    $configPath = Resolve-ConfigPath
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
    } elseif ($configPath.EndsWith('.json')) {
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
            Write-Host "Merge the snippet from: $(Join-Path $source 'references\playwright-mcp.jsonc')"
            Write-Host 'Or run: opencode mcp add playwright -- npx -y @playwright/mcp@latest'
            Write-Host 'No existing config was overwritten.'
        }
    } else {
        Write-Host "Found JSONC config; did not alter it. Merge the snippet from: $(Join-Path $source 'references\playwright-mcp.jsonc')"
        Write-Host 'Or run: opencode mcp add playwright -- npx -y @playwright/mcp@latest'
    }
}

# --- Optional helper dependencies and browser ---
if ($InstallTools -or $InstallChromium) {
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
Write-Host '  1. Run /reload in OpenCode (skills, commands, and MCP config hot-reload; no restart needed).'
Write-Host '  2. Run /mcps and confirm Playwright is connected if MCP was configured.'
Write-Host '  3. In a game project, run: /game-screenshot inspect this game and prepare a capture plan.'
if ($Link) { Write-Host "  Skill source (linked): $kitRoot" } else { Write-Host "  Skill location: $destination" }

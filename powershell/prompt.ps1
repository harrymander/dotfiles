# Customises the PowerShell prompt (coloured path, exit code) and optionally shows git status
# (port of the git part of bash/prompt.bash)
#
# Enable from $PROFILE, before any tool that wraps the prompt (e.g. zoxide):
#   $PowerShellPromptShowGit = $true   # $false hides git info
#   . "$HOME\dotfiles\powershell\prompt.ps1"

function Get-GitPromptStatus {
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { return $null }

    $lines = & git -c core.quotepath=off status --porcelain=v2 --branch --show-stash 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $lines) { return $null }

    $branch = $null; $oid = $null; $upstream = $null
    $ahead = 0; $behind = 0; $stash = 0
    $modified = $false; $untracked = $false; $staged = $false; $unmerged = $false

    foreach ($line in $lines) {
        if ($line.StartsWith('# branch.oid ')) { $oid = $line.Substring(13) }
        elseif ($line.StartsWith('# branch.head ')) { $branch = $line.Substring(14) }
        elseif ($line.StartsWith('# branch.upstream ')) { $upstream = $line.Substring(18) }
        elseif ($line.StartsWith('# branch.ab ')) {
            if ($line -match '\+(\d+) -(\d+)') { $ahead = [int]$Matches[1]; $behind = [int]$Matches[2] }
        }
        elseif ($line.StartsWith('# stash ')) { $stash = [int]$line.Substring(8) }
        elseif ($line.StartsWith('? ')) { $untracked = $true }
        elseif ($line.StartsWith('u ')) { $unmerged = $true }
        elseif ($line.StartsWith('1 ') -or $line.StartsWith('2 ')) {
            $xy = $line.Substring(2, 2)
            if ($xy[0] -ne '.') { $staged = $true }
            if ($xy[1] -ne '.') { $modified = $true }
        }
    }

    $gitDir = & git rev-parse --git-dir 2>$null
    $rebasing = $gitDir -and ((Test-Path (Join-Path $gitDir 'rebase-merge')) -or (Test-Path (Join-Path $gitDir 'rebase-apply')))

    $detached = $branch -eq '(detached)'
    if ($detached) {
        $branch = 'detached@' + $(if ($oid -and $oid.Length -ge 7) { $oid.Substring(0, 7) } else { $oid })
    }

    [pscustomobject]@{
        Branch = $branch; Detached = $detached; Upstream = $upstream
        Ahead = $ahead; Behind = $behind; Stash = $stash
        Modified = $modified; Untracked = $untracked; Staged = $staged
        Unmerged = $unmerged; Rebasing = [bool]$rebasing
    }
}

function Get-GitPromptText {
    param($Status, [string]$Reset)

    $yellow = "$([char]27)[33m"
    $current = if ($Status.Unmerged -or $Status.Rebasing) { $yellow } else { $Reset }

    $text = ' ('
    if ($Status.Rebasing) { $text += 'rebasing ' }
    $text += $Status.Branch
    if ($Status.Modified) { $text += '*' }
    if ($Status.Untracked) { $text += '?' }
    if ($Status.Staged) { $text += '+' }

    if (-not $Status.Detached -and $Status.Upstream) {
        if ($Status.Ahead -and $Status.Behind) {
            $text += " $yellow+$($Status.Ahead)/-$($Status.Behind):$($Status.Upstream)$current"
        }
        elseif ($Status.Ahead) { $text += " +$($Status.Ahead):$($Status.Upstream)" }
        elseif ($Status.Behind) { $text += " -$($Status.Behind):$($Status.Upstream)" }
    }
    elseif (-not $Status.Detached) {
        $text += ' [not tracked]'
    }

    if ($Status.Stash) { $text += " stash=$($Status.Stash)" }
    $text += ')'

    return "$current$text$Reset"
}

function global:prompt {
    $success = $?
    $exitCode = $global:LASTEXITCODE

    $esc = [char]27
    $reset = "$esc[0m"
    $blue = "$esc[1;34m"
    $red = "$esc[31m"

    $location = $executionContext.SessionState.Path.CurrentLocation
    $out = "PS $blue$location$reset"

    if ($location.Provider.Name -eq 'FileSystem' -and $global:PowerShellPromptShowGit) {
        $status = Get-GitPromptStatus
        if ($status) { $out += Get-GitPromptText -Status $status -Reset $reset }
    }

    if (-not $success) {
        $code = if ($exitCode) { $exitCode } else { 1 }
        $out += " $red[$code]$reset"
    }

    $global:LASTEXITCODE = $exitCode
    return "$out> "
}

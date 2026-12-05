<#
.SYNOPSIS
Loads the issues of one course day into the tracker of the repo in the current folder.

.DESCRIPTION
Day 1, the default, loads the backlog of 15 issues from backlog-<stack>.json.
Day 2 loads six issues from day2-<stack>.json: the feature request, the report pack spec issue and its four tickets.
Routes A and B put the issues into GitHub Issues through the gh command.
They first create the labels the issues need, if they are missing.
On Day 2 each ticket is also made a sub-issue of the spec issue.
Route C writes the issues into the local markdown tracker under .scratch.
It works out the stack from the repo. A Python repo has pyproject.toml at its root. A .NET repo has a solution file there.
The script is safe to run twice. It skips an issue whose title already exists, even when that issue is closed.
It runs on Windows PowerShell 5.1 and needs no administrator rights.

.EXAMPLE
powershell -ExecutionPolicy Bypass -File ..\kit\load-backlog.ps1 -Route A -DryRun

.EXAMPLE
powershell -ExecutionPolicy Bypass -File ..\kit\load-backlog.ps1 -Route C -Day 2 -DryRun
#>
[CmdletBinding()]
param(
    # Optional. Leave it out and the script uses the stack of your practice repo. Any letter case works.
    [ValidateSet('python', 'dotnet')]
    [string]$Stack,

    [Parameter(Mandatory = $true)]
    [ValidateSet('A', 'B', 'C')]
    [string]$Route,

    # Optional. The course day whose issues to load. Leave it out for Day 1.
    [ValidateRange(1, 2)]
    [int]$Day = 1,

    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'


$MaxWidth = 120
$Utf8NoBom = New-Object System.Text.UTF8Encoding $false

# The two category labels and the five state labels of the triage skill, with their defaults.
$LabelSpecs = @(
    @{ Role = 'bug';             Color = 'd73a4a'; Text = 'Something is not working' },
    @{ Role = 'enhancement';     Color = 'a2eeef'; Text = 'New feature or request' },
    @{ Role = 'needs-triage';    Color = 'fbca04'; Text = 'Maintainer needs to evaluate this issue' },
    @{ Role = 'needs-info';      Color = 'd876e3'; Text = 'Waiting on reporter for more information' },
    @{ Role = 'ready-for-agent'; Color = '0e8a16'; Text = 'Fully specified, ready for an AFK agent' },
    @{ Role = 'ready-for-human'; Color = '1d76db'; Text = 'Requires human implementation' },
    @{ Role = 'wontfix';         Color = 'ffffff'; Text = 'Will not be actioned' }
)
# The colour of a feature label on Day 2, such as report-pack.
$FeatureLabelColor = 'c5def5'
# gh makes a sub-issue at create time from this version on.
$ParentFlagVersion = [version]'2.94'

function Hide-Secret([string]$Text) {
    # Masks anything shaped like a GitHub token before the script prints it.
    $Text = $Text -replace 'gh[pousr]_[A-Za-z0-9]{20,}', '<hidden>'
    return ($Text -replace 'github_pat_[A-Za-z0-9_]{20,}', '<hidden>')
}

function Format-Line([string]$Text) {
    $Text = Hide-Secret $Text
    if ($Text.Length -gt $MaxWidth) { $Text = $Text.Substring(0, $MaxWidth - 3) + '...' }
    return $Text
}

function Write-Line([string]$Text) {
    Write-Host (Format-Line $Text)
}

function Stop-Loader([string]$Message) {
    # Prints one clear error line, wrapped at the width limit, then stops with exit code 1.
    $text = Hide-Secret ('ERROR: ' + $Message)
    while ($text.Length -gt $MaxWidth) {
        $cut = $text.LastIndexOf(' ', $MaxWidth - 1)
        if ($cut -lt 20) { $cut = $MaxWidth - 1 }
        [Console]::Error.WriteLine($text.Substring(0, $cut))
        $text = '  ' + $text.Substring($cut).TrimStart()
    }
    [Console]::Error.WriteLine($text)
    exit 1
}

function Invoke-Native {
    # Runs a command and returns its exit code and text, without stopping on stderr output.
    param([string]$Exe, [string[]]$Arguments)
    $ErrorActionPreference = 'Continue'
    $out = New-Object System.Collections.Generic.List[string]
    $err = New-Object System.Collections.Generic.List[string]
    & $Exe @Arguments 2>&1 | ForEach-Object {
        if ($_ -is [System.Management.Automation.ErrorRecord]) { $err.Add($_.ToString()) }
        else { $out.Add([string]$_) }
    }
    return [pscustomobject]@{
        Code = $LASTEXITCODE
        Out  = ($out -join "`n").Trim()
        Err  = ($err -join "`n").Trim()
    }
}

function ConvertTo-NativeArg([string]$Value) {
    # Windows PowerShell 5.1 drops inner double quotes when it calls an exe, so they are escaped.
    if ($PSVersionTable.PSVersion -lt [version]'7.3') { return ($Value -replace '"', '\"') }
    return $Value
}

function Get-Slug([string]$Title) {
    $slug = ($Title.ToLowerInvariant() -replace '[^a-z0-9]+', '-').Trim('-')
    if ($slug -eq '') { $slug = 'issue' }
    return $slug
}

function Get-IssueNumber([string]$Id) {
    if ($Id -notmatch '(\d\d)$') { Stop-Loader "The issue id '$Id' does not end in two digits." }
    return $Matches[1]
}

function Get-TitlesInFolder([string]$Folder) {
    # Reads the first line of each tracker file, in the form "# 01: Title", and maps the title to the file name.
    $found = @{}
    if (Test-Path -LiteralPath $Folder) {
        foreach ($file in Get-ChildItem -LiteralPath $Folder -Filter '*.md' -File) {
            $first = [System.IO.File]::ReadAllLines($file.FullName, $Utf8NoBom) | Select-Object -First 1
            if ($first -match '^#\s*\d+:\s*(.+?)\s*$') { $found[$Matches[1]] = $file.Name }
        }
    }
    return $found
}

function Write-TrackerFile([string]$Path, [string]$Text) {
    $folder = Split-Path $Path -Parent
    if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
    [System.IO.File]::WriteAllText($Path, $Text, $Utf8NoBom)
}

function Connect-GitHub {
    # Checks gh, the sign in and the origin repo, and returns the repo as owner/name. Writes nothing.
    if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
        Stop-Loader 'gh was not found on PATH. Routes A and B need the GitHub CLI. Use route C if gh is not available.'
    }
    $login = Invoke-Native gh @('api', 'user', '--jq', '.login')
    if ($login.Code -ne 0 -or -not $login.Out) {
        $why = "$($login.Err) $($login.Out)"
        if ($why -match 'dial tcp|proxyconnect|no such host|error connecting|internet connection|timed? ?out|connection refused|could not resolve|unreachable|actively refused') {
            Stop-Loader 'gh could not reach github.com. Check the network, then run this script again.'
        }
        Stop-Loader 'gh is not signed in to github.com. Run gh auth login, then run this script again.'
    }

    # The target comes from the origin remote. gh on its own may pick the upstream repo, which is public.
    $remote = Invoke-Native git @('remote', 'get-url', 'origin')
    if ($remote.Code -ne 0 -or -not $remote.Out) {
        Stop-Loader 'This repo has no origin remote. Point origin at your own GitHub repo, or use route C.'
    }
    if ($remote.Out -notmatch 'github\.com[:/]([^/]+)/([^/]+?)(\.git)?/?$') {
        # Print the owner and repo name only. The URL can hold a password or a token.
        $named = 'The origin remote'
        if ($remote.Out -match '([^/:@]+)/([^/]+?)(\.git)?/?$') { $named = "The origin remote $($Matches[1])/$($Matches[2])" }
        Stop-Loader "$named is not on github.com. Point origin at your own GitHub repo, or use route C."
    }
    $target = "$($Matches[1])/$($Matches[2])"
    $view = Invoke-Native gh @('repo', 'view', $target, '--json', 'nameWithOwner,visibility,hasIssuesEnabled')
    if ($view.Code -ne 0) { Stop-Loader "gh cannot read the repo $target. $($view.Err)" }
    $info = $view.Out | ConvertFrom-Json
    if ($info.visibility -eq 'PUBLIC') {
        Stop-Loader "The repo $($info.nameWithOwner) is public. Load the backlog into your own private repo only."
    }
    if (-not $info.hasIssuesEnabled) {
        Stop-Loader "Issues are turned off in $($info.nameWithOwner). Turn them on in the repo settings."
    }
    Write-Line "Signed in as $($login.Out). Target repo is $($info.nameWithOwner), which is $($info.visibility.ToLower())."
    Write-Line "Every gh call that reads or writes the repo names it with --repo $target."
    # A second guard. Any gh call that left out --repo would still land on the origin repo and never on upstream.
    $env:GH_REPO = $target
    return $target
}

function Add-MissingLabels([string]$Repo, $Wanted) {
    # Creates each wanted label that the repo lacks. Each entry has a Name, a Color and a Text.
    $labelList = Invoke-Native gh @('label', 'list', '--repo', $Repo, '--limit', '500', '--json', 'name')
    if ($labelList.Code -ne 0) { Stop-Loader "gh cannot list the labels of $Repo. $($labelList.Err)" }
    $haveLabels = @{}
    foreach ($l in ($labelList.Out | ConvertFrom-Json)) { if ($l) { $haveLabels[$l.name.ToLowerInvariant()] = $true } }
    $made = 0
    $there = 0
    foreach ($spec in $Wanted) {
        $name = $spec.Name
        if ($haveLabels.ContainsKey($name.ToLowerInvariant())) { $there++; continue }
        if (-not $DryRun) {
            $result = Invoke-Native gh @('label', 'create', (ConvertTo-NativeArg $name), '--repo', $Repo,
                '--color', $spec.Color, '--description', (ConvertTo-NativeArg $spec.Text), '--force')
            if ($result.Code -ne 0) { Stop-Loader "gh could not create the label $name. $($result.Err)" }
        }
        $made++
        Write-Line "  label  $verb  $name"
    }
    return [pscustomobject]@{ Made = $made; There = $there }
}

function Write-LabelSummary($Counts) {
    if ($DryRun) {
        Write-Line "Labels: $($Counts.Made) would be created, $($Counts.There) already there."
    } else {
        Write-Line "Labels: $($Counts.Made) created, $($Counts.There) already there."
    }
}

function Get-IssuesByTitle([string]$Repo) {
    $issueList = Invoke-Native gh @('issue', 'list', '--repo', $Repo, '--state', 'all', '--limit', '1000',
        '--json', 'number,title,state')
    if ($issueList.Code -ne 0) { Stop-Loader "gh cannot list the issues of $Repo. $($issueList.Err)" }
    $byTitle = @{}
    foreach ($i in ($issueList.Out | ConvertFrom-Json)) { if ($i) { $byTitle[$i.title.Trim()] = $i } }
    return $byTitle
}

# 1. The practice repo. The script finds it first and writes nothing until it is sure.
$WrongFolder = 'This folder is not the root of a practice repo. Run this script from the folder of your practice repo.'
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Stop-Loader 'git was not found on PATH. Install git or open the terminal the course setup gave you.'
}
$top = Invoke-Native git @('rev-parse', '--show-toplevel')
if ($top.Code -ne 0 -or -not $top.Out) { Stop-Loader $WrongFolder }
$repoRoot = $top.Out -replace '/', '\'
$repoStacks = @()
if (Test-Path -LiteralPath (Join-Path $repoRoot 'pyproject.toml') -PathType Leaf) { $repoStacks += 'python' }
if (@(Get-ChildItem -LiteralPath $repoRoot -File | Where-Object { $_.Extension -in '.sln', '.slnx' }).Count -gt 0) {
    $repoStacks += 'dotnet'
}
if ($repoStacks.Count -eq 0) { Stop-Loader $WrongFolder }
if ($Stack) {
    $Stack = $Stack.ToLowerInvariant()
    if ($repoStacks -notcontains $Stack) {
        Stop-Loader "You named the stack $Stack but this repo is a $($repoStacks -join ' and ') repo. Leave out -Stack or name $($repoStacks -join ' or ')."
    }
} elseif ($repoStacks.Count -eq 1) {
    $Stack = $repoStacks[0]
} else {
    Stop-Loader 'This repo looks like both python and dotnet. Name the stack with -Stack python or -Stack dotnet.'
}

# 2. The issue file.
$DataName = "backlog-$Stack.json"
if ($Day -eq 2) { $DataName = "day2-$Stack.json" }
$DataFile = Join-Path $PSScriptRoot $DataName
if (-not (Test-Path -LiteralPath $DataFile -PathType Leaf)) {
    Stop-Loader "There is no issue file at $DataFile. Keep $DataName next to this script."
}
try {
    $data = [System.IO.File]::ReadAllText((Resolve-Path -LiteralPath $DataFile).Path, $Utf8NoBom) | ConvertFrom-Json
} catch {
    Stop-Loader "The issue file $DataFile is not valid JSON."
}
$issues = @($data.issues | Where-Object { $_ })
if ($issues.Count -eq 0) { Stop-Loader "The issue file $DataFile holds no issues." }
foreach ($issue in $issues) {
    if (-not $issue.id -or -not $issue.title -or -not $issue.body) {
        Stop-Loader "Every issue in $DataFile needs an id, a title and a body."
    }
}
if ($Day -eq 2) {
    # A Day 2 issue has a kind. A spec issue and its tickets name their feature, and the spec comes first.
    if ($data.stack -ne $Stack) { Stop-Loader "The issue file $DataFile is for the stack $($data.stack), not $Stack." }
    $specSeen = @{}
    foreach ($issue in $issues) {
        if ($issue.kind -notin 'request', 'spec', 'ticket') {
            Stop-Loader "The issue $($issue.id) in $DataFile needs a kind of request, spec or ticket."
        }
        if ($issue.kind -ne 'request' -and $issue.feature -notmatch '^[a-z0-9]+(-[a-z0-9]+)*$') {
            Stop-Loader "The issue $($issue.id) in $DataFile needs a feature name in lower case with hyphens."
        }
        if ($issue.kind -eq 'spec') { $specSeen[$issue.feature] = $true }
        if ($issue.kind -eq 'ticket' -and -not $specSeen.ContainsKey($issue.feature)) {
            Stop-Loader "The ticket $($issue.id) in $DataFile comes before the spec issue of its feature."
        }
    }
}
$mode = 'GitHub'
if ($Route -eq 'C') { $mode = 'local markdown' }
$verb = 'created'
if ($DryRun) { $verb = 'would create' }
if ($Day -eq 2) {
    Write-Line "Backlog loader, Day 2. Stack $Stack, route $Route, $mode tracker. $($issues.Count) issues in $DataName."
} else {
    Write-Line "Backlog loader. Stack $Stack, route $Route, $mode tracker. $($issues.Count) issues in $DataName."
}
if ($DryRun) { Write-Line 'Dry run. Nothing is changed.' }

$created = 0
$skipped = 0

if ($Route -eq 'C' -and $Day -eq 2) {
    # 3a. Day 2 on the local route. The request goes in the backlog folder as on Day 1.
    # A spec goes to .scratch\<feature>\spec.md and its tickets to .scratch\<feature>\issues, as the skills keep them.
    $scratch = Join-Path $repoRoot '.scratch'
    Write-Line "Tracker folder is .scratch in $(Split-Path $repoRoot -Leaf). Each line gives a path inside it."
    foreach ($issue in $issues) {
        $title = $issue.title.Trim()
        $body = ($issue.body -replace "`r`n", "`n").TrimEnd()
        $status = ''
        if (@($issue.labels) -contains 'ready-for-agent') { $status = "Status: ready-for-agent`n`n" }
        $tag = '{0,-8}' -f $issue.id
        if ($issue.kind -eq 'spec') {
            $relative = "$($issue.feature)\spec.md"
            $path = Join-Path $scratch $relative
            if (Test-Path -LiteralPath $path) {
                $first = [System.IO.File]::ReadAllLines($path, $Utf8NoBom) | Select-Object -First 1
                $skipped++
                if ($first -match '^#\s*(.+?)\s*$' -and $Matches[1] -eq $title) {
                    Write-Line "  $tag  skipped, title already in $relative"
                } else {
                    Write-Line "  $tag  skipped, $relative exists with another title"
                }
                continue
            }
            $text = "# $title`n`n$status$body`n"
        } else {
            $nn = Get-IssueNumber $issue.id
            $folder = 'backlog\issues'
            if ($issue.kind -eq 'ticket') { $folder = "$($issue.feature)\issues" }
            $name = "$nn-$(Get-Slug $title).md"
            $relative = "$folder\$name"
            $path = Join-Path $scratch $relative
            $existing = Get-TitlesInFolder (Join-Path $scratch $folder)
            if ($existing.ContainsKey($title)) {
                $skipped++
                Write-Line "  $tag  skipped, title already in $($existing[$title])"
                continue
            }
            if (Test-Path -LiteralPath $path) {
                $skipped++
                Write-Line "  $tag  skipped, $name exists with another title"
                continue
            }
            $text = "# ${nn}: $title`n`n$status$body`n"
        }
        if (-not $DryRun) { Write-TrackerFile $path $text }
        $created++
        Write-Line "  $tag  $verb  $relative"
    }
} elseif ($Route -eq 'C') {
    # 3a. The local route writes one file per issue. The first line is the number and title. There is no Status line.
    $issueDir = Join-Path $repoRoot '.scratch\backlog\issues'
    Write-Line "Tracker folder is .scratch\backlog\issues in $(Split-Path $repoRoot -Leaf)."
    $existing = Get-TitlesInFolder $issueDir
    foreach ($issue in $issues) {
        $nn = Get-IssueNumber $issue.id
        $title = $issue.title.Trim()
        $name = "$nn-$(Get-Slug $title).md"
        $path = Join-Path $issueDir $name
        if ($existing.ContainsKey($title)) {
            $skipped++
            Write-Line "  $nn  skipped, title already in $($existing[$title])"
            continue
        }
        if (Test-Path -LiteralPath $path) {
            $skipped++
            Write-Line "  $nn  skipped, $name exists with another title"
            continue
        }
        if (-not $DryRun) {
            $body = ($issue.body -replace "`r`n", "`n").TrimEnd()
            Write-TrackerFile $path "# ${nn}: $title`n`n$body`n"
        }
        $created++
        Write-Line "  $nn  $verb  $name"
    }
} elseif ($Day -eq 2) {
    # 3b. Day 2 on GitHub. Labels first, then the issues in file order, so the spec issue has a number before its tickets.
    $repo = Connect-GitHub
    $wanted = @()
    $names = @()
    foreach ($issue in $issues) { foreach ($l in @($issue.labels)) { if ($l -and $names -notcontains $l) { $names += $l } } }
    foreach ($name in $names) {
        $known = @($LabelSpecs | Where-Object { $_.Role -eq $name })
        if ($known.Count -gt 0) {
            $wanted += @{ Name = $name; Color = $known[0].Color; Text = $known[0].Text }
        } else {
            $wanted += @{ Name = $name; Color = $FeatureLabelColor; Text = "Tickets of the $name feature" }
        }
    }
    $labelCounts = Add-MissingLabels $repo $wanted

    $haveTitles = Get-IssuesByTitle $repo
    $ghVersion = [version]'0.0'
    $versionText = Invoke-Native gh @('--version')
    if ($versionText.Out -match 'gh version (\d+)\.(\d+)') { $ghVersion = [version]"$($Matches[1]).$($Matches[2])" }
    $specNumbers = @{}
    $bodyFile = [System.IO.Path]::GetTempFileName()
    try {
        foreach ($issue in $issues) {
            $tag = '{0,-8}' -f $issue.id
            $title = $issue.title.Trim()
            $labels = @($issue.labels | Where-Object { $_ })
            $labelText = 'none'
            if ($labels.Count -gt 0) { $labelText = $labels -join ', ' }
            if ($haveTitles.ContainsKey($title)) {
                $old = $haveTitles[$title]
                if ($issue.kind -eq 'spec') { $specNumbers[$issue.feature] = [string]$old.number }
                $skipped++
                Write-Line "  $tag  skipped, exists as #$($old.number), $($old.state.ToLower())  $title"
                continue
            }
            $parent = ''
            if ($issue.kind -eq 'ticket' -and $specNumbers.ContainsKey($issue.feature)) { $parent = $specNumbers[$issue.feature] }
            $body = ($issue.body -replace "`r`n", "`n")
            if ($issue.kind -eq 'ticket') {
                if (-not $parent -and -not $DryRun) {
                    Stop-Loader "The spec issue of $($issue.feature) has no number, so the ticket $($issue.id) has no parent."
                }
                $body = "## Parent`n`n#$parent`n`n$body"
            }
            $number = ''
            $note = ''
            if (-not $DryRun) {
                [System.IO.File]::WriteAllText($bodyFile, $body, $Utf8NoBom)
                $createArgs = @('issue', 'create', '--repo', $repo, '--title', (ConvertTo-NativeArg $title), '--body-file', $bodyFile)
                foreach ($l in $labels) { $createArgs += @('--label', $l) }
                $withParent = ($issue.kind -eq 'ticket' -and $ghVersion -ge $ParentFlagVersion)
                $made = $null
                if ($withParent) {
                    $made = Invoke-Native gh ($createArgs + @('--parent', $parent))
                    if ($made.Code -ne 0) {
                        # The repo may take no sub-issue. Make the ticket without the link, unless gh made it already.
                        $again = Get-IssuesByTitle $repo
                        if ($again.ContainsKey($title)) {
                            $made = [pscustomobject]@{ Code = 0; Out = "/issues/$($again[$title].number)"; Err = '' }
                        } else {
                            $made = Invoke-Native gh $createArgs
                        }
                        $note = "gh could not make it a sub-issue of #$parent. The Parent section is the only link."
                    }
                } else {
                    $made = Invoke-Native gh $createArgs
                }
                if ($made.Code -ne 0) {
                    Stop-Loader "gh could not create issue $($issue.id). $created created before it. $($made.Err)"
                }
                if ($made.Out -match '/issues/(\d+)') { $number = $Matches[1] }
                if ($issue.kind -eq 'spec') {
                    if (-not $number) { Stop-Loader "gh created the spec issue $($issue.id) but printed no number. $($made.Out)" }
                    $specNumbers[$issue.feature] = $number
                }
                if ($issue.kind -eq 'ticket' -and -not $withParent -and $number) {
                    # An older gh has no --parent. The REST call takes the database id of the ticket.
                    $dbId = Invoke-Native gh @('api', "repos/$repo/issues/$number", '--jq', '.id')
                    $link = $null
                    if ($dbId.Code -eq 0 -and $dbId.Out) {
                        $link = Invoke-Native gh @('api', '--method', 'POST', "repos/$repo/issues/$parent/sub_issues",
                            '-F', "sub_issue_id=$($dbId.Out)")
                    }
                    if (-not $link -or $link.Code -ne 0) {
                        $note = "gh could not make it a sub-issue of #$parent. The Parent section is the only link."
                    }
                }
            }
            $created++
            $shown = ''
            if ($number) { $shown = "#$number  " }
            Write-Line "  $tag  $verb  $shown$title"
            $detail = "Labels $labelText."
            if ($issue.kind -eq 'ticket') {
                if ($parent) { $detail += " Sub-issue of #$parent." } else { $detail += ' Sub-issue of the spec issue.' }
            }
            Write-Line "            $detail"
            if ($note) { Write-Line "            $note" }
        }
    } finally {
        Remove-Item -LiteralPath $bodyFile -ErrorAction SilentlyContinue
    }
    Write-LabelSummary $labelCounts
} else {
    # 3b. The GitHub routes check first, then add labels, then add issues in file order.
    $repo = Connect-GitHub

    # Label names follow the repo's mapping file when setup has written one.
    $mapFile = Join-Path $repoRoot 'docs\agents\triage-labels.md'
    $mapping = @{}
    if (Test-Path -LiteralPath $mapFile) {
        foreach ($line in [System.IO.File]::ReadAllLines($mapFile, $Utf8NoBom)) {
            if ($line -match '^\|\s*`([a-z-]+)`\s*\|\s*`([^`]+)`\s*\|') { $mapping[$Matches[1]] = $Matches[2] }
        }
    }
    $wanted = @()
    foreach ($spec in $LabelSpecs) {
        $name = $spec.Role
        if ($mapping.ContainsKey($name)) { $name = $mapping[$name] }
        $wanted += @{ Name = $name; Color = $spec.Color; Text = $spec.Text }
    }
    $labelCounts = Add-MissingLabels $repo $wanted
    $haveTitles = Get-IssuesByTitle $repo

    $bodyFile = [System.IO.Path]::GetTempFileName()
    try {
        foreach ($issue in $issues) {
            $nn = Get-IssueNumber $issue.id
            $title = $issue.title.Trim()
            if ($haveTitles.ContainsKey($title)) {
                $skipped++
                Write-Line "  $nn  skipped, exists as #$($haveTitles[$title].number), $($haveTitles[$title].state.ToLower())  $title"
                continue
            }
            $number = ''
            if (-not $DryRun) {
                [System.IO.File]::WriteAllText($bodyFile, ($issue.body -replace "`r`n", "`n"), $Utf8NoBom)
                $made = Invoke-Native gh @('issue', 'create', '--repo', $repo, '--title', (ConvertTo-NativeArg $title),
                    '--body-file', $bodyFile)
                if ($made.Code -ne 0) {
                    Stop-Loader "gh could not create issue $nn. $created created before it. $($made.Err)"
                }
                if ($made.Out -match '/issues/(\d+)') { $number = "#$($Matches[1])  " }
            }
            $created++
            Write-Line "  $nn  $verb  $number$title"
        }
    } finally {
        Remove-Item -LiteralPath $bodyFile -ErrorAction SilentlyContinue
    }
    Write-LabelSummary $labelCounts
}

if ($Route -ne 'C' -and $created -gt 0 -and -not $DryRun) {
    Write-Line 'GitHub numbers issues and pull requests in one sequence, so a number can differ from the id. Find an issue by its title.'
}
if ($skipped -gt 0) {
    Write-Line 'An issue with the same title counts as existing, even when it is closed. The script never reopens or recreates it.'
}
if ($DryRun) {
    Write-Line "Summary: $created issues would be created, $skipped skipped, $($issues.Count) in the file."
} else {
    Write-Line "Summary: $created issues created, $skipped skipped, $($issues.Count) in the file."
}
exit 0

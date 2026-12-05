# Load the backlog

## Day 1

The 15 backlog issues for the 15:00 lab do not come with the clone. This script puts them in your tracker.

1. Open PowerShell in the folder of your practice repo. That is the folder that holds `pyproject.toml` for a Python repo or the solution file for a .NET repo. The script stops with a message and writes nothing if it finds neither.
2. Pick your route. It is the one the machine check gave you. The script works out your stack from the repo. You can name it with `-Stack python` or `-Stack dotnet`. If the name does not match the repo, the script stops and writes nothing.
3. Run a dry run first. It prints what the script would do and changes nothing.

```powershell
# Route A
powershell -ExecutionPolicy Bypass -File ..\kit\load-backlog.ps1 -Route A -DryRun
# Route B
powershell -ExecutionPolicy Bypass -File ..\kit\load-backlog.ps1 -Route B -DryRun
# Route C
powershell -ExecutionPolicy Bypass -File ..\kit\load-backlog.ps1 -Route C -DryRun
```

4. Run the same command without `-DryRun`.

On route A or B the script needs `gh`, signed in. It reads the repo from `origin` and passes that repo by name on every `gh` call, so nothing can land on the trainer's public repo, which is your `upstream`. It refuses a public repo.
A new GitHub repo has a set of default labels, among them `wontfix`. It lacks `needs-triage`, `needs-info`, `ready-for-agent` and `ready-for-human`. The setup skill of Day 1 lab 2 may have made those four. The script creates any of them that is missing. If your repo has a `docs/agents/triage-labels.md` file, the script uses the label names in it.
Then it creates 15 issues.

GitHub gives issues and pull requests one shared run of numbers. A pull request that exists first takes a number, so an issue number can be higher than its file number. The script does not use the numbers. It matches issues by title. In the lab, find an issue by its title and not by its number.
On route C it writes 15 files to `.scratch\backlog\issues` in your repo.

The script is safe to run twice. It skips any issue whose title is already in the tracker. The loader counts a closed issue as present. It never reopens or recreates an issue you closed. To start again, use a fresh repo. The last line gives the count.

The path `..\kit` is relative to the root of your repo, with your kit beside it as on Day 1. If your kit is somewhere else, change `..\kit` to its path.

## Day 2

At 09:00 on Day 2 the same script loads six more issues. Add `-Day 2` to the command. Without it the script loads the Day 1 backlog.

1. Open PowerShell in the folder of your practice repo, as on Day 1.
2. Run a dry run first. It prints the six issues and changes nothing.

```powershell
# Route A
powershell -ExecutionPolicy Bypass -File ..\kit\load-backlog.ps1 -Route A -Day 2 -DryRun
# Route B
powershell -ExecutionPolicy Bypass -File ..\kit\load-backlog.ps1 -Route B -Day 2 -DryRun
# Route C
powershell -ExecutionPolicy Bypass -File ..\kit\load-backlog.ps1 -Route C -Day 2 -DryRun
```

3. Run the same command without `-DryRun`.

These are the six issues.

| Issue | Labels on route A or B | When you use it |
|---|---|---|
| The feature request | None | 09:00 |
| The spec issue of the report pack | `ready-for-agent` | 15:00 |
| The four tickets of the report pack | `ready-for-agent` and `report-pack` | 15:00 |

On route A or B the script creates the label `report-pack` if your repo lacks it. It creates the spec issue before the tickets. Each ticket starts with a `Parent` section that gives the number of the spec issue. The script also makes each ticket a sub-issue of the spec issue. If your repo takes no sub-issue, the script says so and carries on. The `Parent` section is then the only link.

On route C the script writes six files in your repo.

| Issue | File |
|---|---|
| The feature request | `.scratch\backlog\issues\16-<title>.md` |
| The spec issue | `.scratch\report-pack\spec.md` |
| The four tickets | `.scratch\report-pack\issues\01-<title>.md` to `04-<title>.md` |

The spec issue and each ticket hold the line `Status: ready-for-agent`. The feature request has no status line, as the Day 1 issues have none.

The ticket loop takes the four tickets and nothing else when you pass `-Feature report-pack`.

The Day 2 run is safe to run twice, by the same rule as Day 1. It skips any issue whose title is already in the tracker, even a closed one.

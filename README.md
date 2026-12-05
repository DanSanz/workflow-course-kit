# Workflow course kit

This folder is the course kit for the three day AI coding workflow course.
Clone it to `C:\course\kit` when you arrive on Day 1, beside your practice repo. On Day 2 you use the same folder, as `..\kit` from the root of your repo.

```powershell
git clone https://github.com/DanSanz/workflow-course-kit.git C:\course\kit
```

## What it holds

- `day1\` holds the four Day 1 lab guides, two sheets, four short pages and the slides of the day:
  - `d1-lab1-drive-the-agent.html`
  - `d1-lab2-one-command-build.html`
  - `d1-lab3-rules-become-checks.html`
  - `d1-lab4-problem-to-queue.html`
  - `d1-stretch-goals.html`, for when you finish a lab early
  - `d1-between-the-days.html`, for what to do before Day 2
  - `d1-stretch-goals-lab1.html` to `d1-stretch-goals-lab4.html`, which open the stretch goals at one lab, for the links in the slides
  - `d1-slides.pdf`, the slides of Day 1 as one PDF, which show the day's pages as they build up, with what the trainer said under each one
- `day2\` holds the Day 2 lab guides, the stretch goals sheet and the slides of the day:
  - `d2-lab1-plan-by-interview.html`, the lab guide for lab 1
  - `d2-lab2-prototype-spec-tickets.html`, the lab guide for lab 2
  - `d2-lab3-one-ticket-test-first.html`, the lab guide for lab 3
  - `d2-lab4-unattended-implement-spec.html`, the lab 4 guide for the route that uses the implement-spec skill
  - `d2-lab4-unattended-ticket-loop.html`, the lab 4 guide for the route that uses the ticket loop
  - `d2-stretch-goals.html`, for when you finish a lab early
  - `d2-stretch-goals-lab1.html` to `d2-stretch-goals-lab4.html`, which open the stretch goals at one lab, for the links in the slides
  - `d2-slides.pdf`, the slides of Day 2 as one PDF, which show the day's pages as they build up
- `skill-*.html` are the skill cards, one page for each skill the labs use. Day 2 adds these eleven, one line each:
  - `skill-grilling.html`: the agent builds on a misunderstanding, so it questions you until the plan is clear
  - `skill-grill-with-docs.html`: decisions made while planning get lost, so the agent records them in the project docs
  - `skill-prototype.html`: some questions cannot be settled by talking, so you build a small throwaway to find out
  - `skill-to-spec.html`: the agreed plan lives only in a chat, so you turn it into a spec document
  - `skill-to-tickets.html`: tasks overflow the context window, so you slice the spec into small tickets
  - `skill-tdd.html`: tests written after the code just restate it, so you write the test first
  - `skill-handoff.html`: context fills up and answers get worse, so you hand the work to a fresh session
  - `skill-implement.html`: a ticket built without tests or review drifts, so you build one ticket test first and review it
  - `skill-implement-spec.html`: running tickets by hand is slow, so one run builds every ready ticket of a spec
  - `skill-diagnosing-bugs.html`: the agent guesses at fixes, so it reproduces the bug before it changes code
  - `skill-pr.html`: a pull request is hard to judge quickly, so it carries evidence and says how deep to read
- `skill-map.html` is the skill map, the 19 skills the course teaches on one page.
- `workflow-diagram.html` is the workflow step by step from the skill map, on a page of its own: point at a skill or a document to see what it connects to.
- `alt-*.html` are the alternatives cards, one page for each workflow step. Day 2 adds these three, one line each:
  - `alt-s3-plan-and-slice.html`: the other ways to plan and slice the work for step 3
  - `alt-s4-delegate-and-build.html`: the other ways to delegate the build for step 4
  - `alt-s5-verify.html`: the other ways to prove the change for step 5
- `watch-list.html` is the watch list.
- `handout.css` is the stylesheet that every page uses. Keep it in this folder.
- `zoom.js` keeps one zoom level for every page. Keep it in this folder.
- `check-machine.ps1` is the machine check you run as you arrive.
- `load-backlog.ps1` loads the Day 1 backlog for Day 1 lab 4 and the six Day 2 issues for Day 2 lab 1. `load-backlog.md` says how to run it.
- `backlog-python.json` and `backlog-dotnet.json` hold the backlog issues. Keep them next to the loader.
- `day2-python.json` and `day2-dotnet.json` hold the six Day 2 issues for Day 2 lab 1. Keep them next to the loader.
- `day2-bad-evidence-pr-python.md` and `day2-bad-evidence-pr-dotnet.md` hold the body of the pull request that you read in Day 2 lab 4.

## Refresh your copy of the kit

The kit gains its Day 2 files before Day 2. If you cloned it before that, refresh your copy with these two commands, run from the root of your repo:

```powershell
git -C ..\kit fetch origin
git -C ..\kit reset --hard origin/main
```

The second command makes the folder match the current kit and drops any change you made inside it. Copy a file you edited to another folder first.
Check the refresh with `Test-Path ..\kit\day2\d2-slides.pdf`, which prints `True`.

## Open a lab guide

Open the file in your browser. You can double click it in File Explorer, or run this command:

```powershell
Start-Process C:\course\kit\day1\d1-lab1-drive-the-agent.html
```

On Day 2 open the lab guide the same way from the root of your repo, for example `Start-Process ..\kit\day2\d2-lab1-plan-by-interview.html`.

Pick your agent and your stack at the top of a lab guide. The page hides the commands you do not need.

## Run the machine check

Run this command in Windows PowerShell when the trainer asks:

```powershell
powershell -ExecutionPolicy Bypass -File C:\course\kit\check-machine.ps1 -AccessTest
```

The check needs `gh`, the GitHub command line tool, signed in to your own account.
With `-AccessTest` it creates a private test repo named `workflow-course-access-test` in your account, pushes to it and opens a pull request in it.
It then tries to delete the repo. Most sign ins lack the permission to delete, so the repo usually stays in place for the day.
Leave it until the trainer says. Then run the `gh repo delete` command that the check printed. If that fails for lack of permission, run `gh auth refresh -h github.com -s delete_repo` once and run the delete again.

If the repo, the push and the pull request all work and GitHub can protect your main branch, the check reports `Route A, own repo with enforced protection`.
If they all work but your GitHub plan does not enforce branch protection on private repos, the check reports `Route B, own repo without enforced protection`.
If you cannot create a repo, the check reports route C and names the step that failed.
If you do not want a test repo in your account, run the command without `-AccessTest`. The check then reports the route as not tested.
In both cases the trainer notes your route.

On the Python stack, if the check says pytest or pyspark is missing, it prints one install line. Run that line once inside your clone of `contributions-pipeline`, after Day 1 lab 1 and before Day 1 lab 2.

Near the end of the output is the line that starts `READ OUT TO THE TRAINER`. Read that line to the trainer. It gives your stack, your agent and your route.

If your kit is in another folder, change `C:\course\kit` or `..\kit` in each command to that folder.

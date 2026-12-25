# New GitHub account / repo setup — Drunken Goddess agent workflow

This folder is a complete, ready-to-upload copy of the repo files needed for the
`agent` workflow (plus the other helper workflows, `tools/`, and `fixssh.sh`).

## What is in this folder

| Path | Needed for | Upload to git repo? |
|---|---|---|
| `.github/workflows/agent.yml` | OpenCode agents (agents 1–7) + auto checkpoints | YES |
| `.github/workflows/*.yml` | Other helper workflows (host/SSH, RDP, Moonlight, etc.) | YES (optional — you can delete ones you don't want) |
| `agent-kit/` | Task files, skills, context, native source snapshot, `action_runner.py`, `checkpoint.py`, `collect_result.py` | YES |
| `tools/`, `fixssh.sh` | Used by some helper workflows | YES |
| `release-assets/native2.tgz` | Full app Resources/build snapshot (`buildcache` release asset, ~390 MB) | **NO — never commit.** Upload as a Release asset (step 3). |
| `SETUP.md`, `.gitignore` | Instructions / ignores `release-assets/` | YES |

`release-assets/native2.tgz` is in `.gitignore` so it will not be committed by accident.

## Steps on the new account

### 1. Create account + public repo
- Use the new GitHub account (not `aminegold1970-bot`).
- Create a new **public** repository (public repos get free GitHub-hosted runner minutes;
  private repos burn your monthly minutes / billing). Any repo name works, e.g. `ios-buildhost`.
- Do NOT reuse the old repo as a remote on the new account.

### 2. Upload the repo files
Everything in this folder **except** `release-assets/` goes to the repo root.
You can do it from a computer with git, or from the phone with `gh`/token:

```sh
cd /var/jb/var/mobile/rebo
git init -b main
git add .            # release-assets/ is ignored by .gitignore
git commit -m "Initial agent workflow + Drunken Goddess kit"
git remote add origin https://github.com/NEWUSER/NEWREPO.git
# push (use the new account's token; never save it in a file)
git push -u origin main
```

If using `gh`, authenticate with the **new** account first or pass a token in the
environment (`GH_TOKEN=... gh ...`) — do not store the token in the repo.

### 3. Create the `buildcache` release with `native2.tgz`
The agent workflow restores the full Resources/build snapshot from a release asset:

```sh
cd /var/jb/var/mobile/rebo
gh release create buildcache release-assets/native2.tgz \
  --repo NEWUSER/NEWREPO \
  --title "Build cache" \
  --notes "native2 snapshot (Resources + build files)" \
  --prerelease
```

Or in the GitHub web UI: **Releases -> Draft a new release**, tag `buildcache`,
attach `release-assets/native2.tgz`, publish (pre-release is fine).

### 4. Secrets
- `agent.yml` needs **no repository secrets**. It uses the built-in `GITHUB_TOKEN`
  (`permissions: contents: write` is already set in the workflow) for the
  `agent-state` checkpoint release and buildcache download.
- Optional: some other workflows (`host2.yml`, `livehost.yml`) use `secrets.LIVE_TOKEN`;
  only add it if you use those.

### 5. Run an agent
Actions tab -> **agent** -> **Run workflow**, or from phone:

```sh
# agent 1 (U13)
gh workflow run agent.yml --repo NEWUSER/NEWREPO -f message="you agent 1 do task"
# agent 2 (U14), ..., agent 7 (U20)
gh workflow run agent.yml --repo NEWUSER/NEWREPO -f message="you agent 2 do task"
```

You can also use the optional `agent` input (1–7) and `model` input.

### 6. Results, checkpoints, downloads
- Every run uploads an artifact `agent-<n>-run-<run_number>` (report, Sources,
  Sources.diff, screenshots, `downloads/`).
- While an agent runs, a checkpoint is uploaded every ~2 minutes to the auto-created
  release tag **`agent-state`** (changed/new workspace files, `downloads/`,
  `~/Downloads`, OpenCode session DB). If the runner dies, the next run for the
  same agent restores the latest checkpoint automatically and resumes.
- List runs: `gh run list --repo NEWUSER/NEWREPO --workflow agent.yml`
- Download a run artifact:
  `gh run download <run-id> --repo NEWUSER/NEWREPO -n agent-<n>-run-<number> -D /var/jb/tmp/...`
- Download latest checkpoint assets:
  `gh release download agent-state --repo NEWUSER/NEWREPO -D /var/jb/tmp/...`

## Notes / caution
- Keep the new account's use reasonable: the `agent` workflow is tied to actual port
  development; avoid keeping RDP/Moonlight/host workflows running 24/7.
- Tell the main agent the new `NEWUSER/NEWREPO` name after creating it if you want the
  phone tools (`/var/jb/var/mobile/tools/macssh.yml`, watchers, or pushing updates)
  pointed at the new repo.

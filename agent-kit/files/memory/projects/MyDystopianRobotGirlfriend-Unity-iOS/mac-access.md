# Mac build host access (as of 2026-12-18 12:56 UTC)

## Host
- SSH user `AmineGold@100.69.40.123` (Tailscale IP). Password is known to the user; **never store it** or any token in memory files.
- Hostname `chi22-dq225-d09c86fc-083c-4936-8182-f234619232a2-DEA02E9BF541.local`; macOS 27.0.1 (26A434), **arm64 Apple M2 Pro (Virtual)**, 5 CPUs, 15 GB RAM, ~39 GB free, SIP disabled.
- Xcode 27.0/27.1/27.2/27.3 versions installed (Xcode 27.1 is `/Applications/Xcode.app` default; **no Xcode 16.4**).
- `brew` at `/opt/homebrew/bin/brew` (not in non-login PATH); has `python3` 3.9, `git`, `curl`, `screen`, `java`. **No** `gh`, `dotnet`, `mono`, `Unity`, `cloudflared`, `bore`, `tmux`.
- Home `/Users/AmineGold`; home key auth installed for the phone key at `/var/jb/tmp/av43/.ssh_mac_key` (private key — do not copy content).

## SSH helpers on phone
- `/var/jb/tmp/av43/macssh 'cmd'` — direct SSH via Tailscale `100.69.40.123`, key auth.
- `/var/jb/tmp/av43/macssh-pub 'cmd'` — SSH via current public tunnel (works without Tailscale on phone). Reads current address from a **secret gist**:
  - gist ID `b6ebe8055778c17d0666383ce3b7edcc` (file `mac-ssh.txt`, stores only `tcp://host:port`).
  - Phone helper uses `gh api gists/$ID` (local `gh` is authenticated as `aminegold1970-bot`).

## Public tunnel (no Tailscale needed on phone)
- Mac runs `/Users/AmineGold/pubtunnel.py` inside `screen -S pubssh` (process owned by AmineGold):
  - Python loop spawns `ssh -T ... -p 443 -R0:localhost:2222 tcp@a.pinggy.io` (Pinggy free TCP tunnel; expires every 60 min, script auto-reconnects and prints new URL).
  - On new URL: writes `~/.pubssh-url`, PATCHes secret gist `mac-ssh.txt` via GitHub API (token stored on Mac `~/.pubtunnel-token`, gist id `~/.pubtunnel-gist-id`; both chmod 600 — **never copy token value**), log at `~/.pubssh.log` (kept small, strips ANSI).
- Tunnel forwards to **`127.0.0.1:2222`**, a second key-only sshd:
  - Config `/etc/ssh/sshd_config_pub`: `ListenAddress 127.0.0.1`, `Port 2222`, `PubkeyAuthentication yes`, `PasswordAuthentication no`, `KbdInteractiveAuthentication no`, `AllowUsers AmineGold`.
  - LaunchDaemon `/Library/LaunchDaemons/local.sshd-pub.plist` (`local.sshd-pub`, runs `/usr/sbin/sshd -D -f /etc/ssh/sshd_config_pub`, KeepAlive, logs `/var/log/sshd-pub.log`).
  - Regular sshd on port 22/Tailscale untouched (still password-enabled; use `macssh` with key).
- Verified from phone: key login works via public gist address; password-only auth refused (`Permission denied (publickey)`).
- Restart public tunnel manually if needed:
  `/var/jb/tmp/av43/macssh 'pkill -f "[p]ubtunnel.py"; screen -wipe; screen -dmS pubssh /usr/bin/python3 /Users/AmineGold/pubtunnel.py'`
- Tunnel URL rotates on reconnect; always use `macssh-pub` or re-read gist, don't trust old host:port.
- Adding `-T`/`LogLevel=ERROR` matters; Pinggy sends ANSI UI, script strips OSC/CSI and only logs URL changes (avoid log growth/API spam).

## Notes / next
- Mac has not yet been used for MDRG port tasks. No Unity editor installed, no readable Unity secrets from GitHub (secrets are write-only), so local Unity builds may be blocked unless user supplies credentials/license; Mac can still run heavy offline tooling (dotnet, AssetRipper, ILSpy, Python content reconstruction, etc.) via brew/curl.
- Be careful with shell quoting through `macssh`: remote login shell is **zsh**, so `echo ===` and unquoted `$SSH` variable splitting fail; use quoted tokens or helper script.

## 2026-12-18 18:50 UTC — public SSH baked into workflow
- `/var/jb/var/mobile/mac.yml` (original backup `/var/jb/tmp/av43/mac.yml.orig_1837`) now includes "Configure Public SSH Access": authorizes phone key, starts key-only localhost:2222 sshd (`/etc/ssh/sshd_config_pub`, LaunchDaemon `local.sshd-pub`), runs Pinggy tunnel publisher with heartbeat, gist update retries, endpoint SSH-banner probe and auto-restart; keepalive re-checks every 60s and restarts sshd/tunnel if dead/stale; URL echoed + step summary.
- Workflow needs repo secret `PUBTUNNEL_TOKEN` (token with gist scope) + optional `PUBTUNNEL_GIST_ID` (defaults to gist `b6ebe8055778c17d0666383ce3b7edcc`); `SSH_AUTHORIZED_KEYS` optional extra keys. Phone helper `macssh-pub` unchanged.
- Validated with js-yaml, `bash -n` on all steps, py_compile and local mock tests for tunnel/URL/gist-disabled/probe-failure-restart.
- 19:01 UTC: Removed Tailscale step and all `TAILSCALE_AUTH_KEY`/`ts_hostname` references at user request; public SSH only. Backup `/var/jb/tmp/av43/mac.yml.bak_before_notailscale_1901`. User will run workflow without `PUBTUNNEL_TOKEN` and paste `PUBLIC SSH ADDRESS` manually.
- `/var/jb/tmp/av43/MAC_ALIVE` is written by background watcher PID 38743 when gist address answers SSH again.

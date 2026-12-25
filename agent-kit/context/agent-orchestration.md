# Agent orchestration — no-VPN 5-agent Windows RDP fleet (2026-12-25)

User binding workflow (supersedes all VPN/OpenVPN/proxy/public-tunnel rules):

- Run **5 concurrent `windows-rdp.yml` GitHub Actions runs**, one per agent number 1–5.
  Each run's run-name is `windows-rdp agent-<n>` and its Tailscale hostname is `agent-<n>`
  (not `rdp-<runid>`). Tailscale is the only remote access path; no VPN/proxy/public tunnel.
- Model variant is `#high` everywhere (`opencode/deepseek-v4.1-flash-free#high` and `#high`
  fallbacks), not `#max`.
- Every agent gets a task; on completion the watchdog assigns the next unit from
  `C:\agent-kit\.agent\queue.json` (the main agent sets it with `rdp-fleet.sh queue <n> U14,U16`,
  and should keep every agent supplied so no RDP stays idle). Fresh or recovered sessions always
  receive prompt `complete` first; new-task prompts start with `u agent <n> - new task assigned: Unit ...`.
- Checkpoints (workspace + OpenCode DB) are saved every 120s and on completion/token-limit to
  release `agent-state`; on free-limit the watchdog sends `complete` first, saves the final
  checkpoint, dispatches a replacement run for `agent-<n>`, then exits the RDP run.
- Reports/sources are synced to the phone under `/var/jb/tmp/opencode/fleet/` by the main agent
  and verified on Mac before unit acceptance.
- Windows hosts cannot run Xcode/simulator: U16/U17 simulator verification must be done on Mac
  and marked PENDING MAC in Windows agent reports. Never fabricate evidence.
- Agents must not touch phone progress files or call `set-progress.sh`.

# Update arpin-hp from this device

Run from the repository root:

```sh
./ops/hp/update-latest.sh
./ops/hp/update-branch.sh fix/codebuddy-intl-conversation-headers
./ops/hp/update-branch.sh some-branch --repository https://github.com/OWNER/9router.git
python3 ops/hp/update.py status
```

Requires Python 3, OpenSSH, Tailscale connectivity, and SSH key access. The default host is arpin@100.73.78.21; override with --host. SSH bypasses the broken system SSH configuration on this device while retaining normal host key verification.

The local PowerShell payload is sent over SSH stdin. Latest installs npm's latest published version. Branch builds the chosen branch on Windows before stopping the running server. Both retain package and data backups under USERPROFILE/9router-maintenance, verify /api/health, and roll back on failure. A 9Router scheduled task launches the tray server outside the SSH session; the owning Windows user must be logged in. Automatic CLI update checks are disabled to preserve branch selection.

Keep the command connected until it finishes. For unattended execution use a detached local job with a log. Update logs and current.json remain on arpin-hp. Backups contain private application data and must never enter Git. Concurrent updates are refused. Provider account functionality requires separate verification beyond the HTTP health check.

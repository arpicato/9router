# Verified deployment: 2026-10-27

arpin-hp runs the global Windows npm package on port 20128. Local helpers were introduced in fc8e9995 and the SSH framing correction in 51928f8e. The canonical scripts live on this device under ops/hp; Windows executes the transmitted payload.

Deployed qianze0628/9router branch fix/codebuddy-intl-conversation-headers at 7e6c7aec28390af0e1c905f33865898501051237, package version 0.5.109, replacing 0.5.95. The successful update ran from 2026-10-27 12:24:53 UTC to 12:31:17 UTC (6 minutes 24 seconds). Backup and package archive: C:\Users\arpin\9router-maintenance\20261027-192453. Status record: C:\Users\arpin\9router-maintenance\current.json. Local full log: /tmp/opencode/hp-update-3.log.

Verified after the updater's SSH session exited: /api/health returned 200; global package version was 0.5.109; task 9Router was running; the launcher used --tray --skip-update --no-browser --port 20128; custom-server.js was running; installed server chunk 5330.js contained X-Conversation-Id. All three local transport tests passed. No provider completion request was made.

The first transport attempt stalled before executing the updater. ReadLine with a single base64 payload avoids waiting for SSH stdin EOF. The first dependency install failed with ECONNRESET before touching the live server. The successful retry used npm's download cache with --fetch-retries=5 and --maxsockets=5 (f2839e0d). Retained failed build directories contain no verified deployment result. Upstream build warnings about lazy dynamic dependencies and missing Unix du did not prevent packaging. The server task has no login trigger and is used only to launch outside SSH; existing login startup settings were preserved.

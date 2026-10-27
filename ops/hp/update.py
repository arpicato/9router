#!/usr/bin/env python3
"""Update the Windows npm installation over Tailscale SSH."""
import argparse
import base64
import json
from pathlib import Path
import subprocess
import sys


def command_script(args):
    if args.mode == 'status':
        return r'''$ProgressPreference='SilentlyContinue'
$ErrorActionPreference='Stop'
$p=Join-Path $env:USERPROFILE '9router-maintenance\current.json'
if (Test-Path $p) { Get-Content $p }
(Invoke-WebRequest http://127.0.0.1:20128/api/health -UseBasicParsing -TimeoutSec 10).StatusCode
'''
    config = base64.b64encode(json.dumps({'branch': args.branch, 'repository': args.repository}).encode()).decode()
    source = base64.b64encode(Path(__file__).with_name('update.ps1').read_bytes()).decode()
    return f'''$ProgressPreference='SilentlyContinue'
$ErrorActionPreference='Stop'
$c=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('{config}')) | ConvertFrom-Json
$s=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('{source}'))
try {{
  if ('{args.mode}' -eq 'latest') {{ & ([scriptblock]::Create($s)) -Latest }}
  else {{ & ([scriptblock]::Create($s)) -Branch $c.branch -Repository $c.repository }}
}} catch {{ [Console]::Error.WriteLine($_.Exception.Message); exit 1 }}
'''


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=['latest', 'branch', 'status'])
    parser.add_argument('branch', nargs='?')
    parser.add_argument('--repository', default='https://github.com/qianze0628/9router.git')
    parser.add_argument('--host', default='arpin@100.73.78.21')
    args = parser.parse_args()
    if (args.mode == 'branch') != bool(args.branch):
        parser.error('supply a branch name only with branch mode')
    bootstrap = '$s=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String([Console]::In.ReadLine())); & ([scriptblock]::Create($s))'
    encoded = base64.b64encode(bootstrap.encode('utf-16le')).decode()
    command = ['ssh', '-F', '/dev/null', '-o', 'BatchMode=yes', '-o', 'ConnectTimeout=15',
               '-o', 'ServerAliveInterval=30', '-o', 'ServerAliveCountMax=6', args.host,
               'powershell.exe -NoProfile -NonInteractive -EncodedCommand ' + encoded]
    try:
        return subprocess.run(command, input=base64.b64encode(command_script(args).encode()) + b"\n", timeout=7200).returncode
    except subprocess.TimeoutExpired:
        print('SSH timed out; inspect the remote maintenance logs before retrying.', file=sys.stderr)
        return 124


if __name__ == '__main__':
    sys.exit(main())

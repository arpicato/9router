"""Local SSH framing checks; never connects to a host or runs an update."""
import argparse
import base64
import importlib.util
import json
from pathlib import Path
import subprocess
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('hp_update', Path(__file__).with_name('update.py'))
updater = importlib.util.module_from_spec(spec)
spec.loader.exec_module(updater)


class UpdateTests(unittest.TestCase):
    def test_branch_arguments_are_data(self):
        branch = "fix/test'; throw 'injected"
        args = argparse.Namespace(mode='branch', branch=branch, repository='https://example.com/repo.git')
        script = updater.command_script(args)
        self.assertNotIn(branch, script)
        encoded = base64.b64encode(json.dumps({'branch': branch, 'repository': args.repository}).encode()).decode()
        self.assertIn(encoded, script)

    def test_large_payload_is_one_line_and_exit_is_propagated(self):
        with patch('sys.argv', ['update.py', 'branch', 'fix/example']), patch.object(updater.subprocess, 'run') as run:
            run.return_value = subprocess.CompletedProcess([], 7)
            self.assertEqual(updater.main(), 7)
            command = run.call_args.args[0]
            bootstrap = base64.b64decode(command[-1].split()[-1]).decode('utf-16le')
            self.assertIn('ReadLine()', bootstrap)
            payload = run.call_args.kwargs['input']
            self.assertGreater(len(payload), 8192)
            self.assertEqual(payload.count(b'\n'), 1)
            self.assertIn(b'-Branch $c.branch', base64.b64decode(payload))

    def test_status_does_not_send_installer(self):
        script = updater.command_script(argparse.Namespace(mode='status'))
        self.assertIn('/api/health', script)
        self.assertNotIn('FromBase64String', script)
        self.assertNotIn('Register-ScheduledTask', script)


if __name__ == '__main__':
    unittest.main()

"""Exercise Nix startup and SSH dispatch with isolated shell environments."""

import os
from pathlib import Path
import subprocess
import shutil
import tempfile
import unittest


ZSHRC = Path(os.environ.get("SHELL_ZSHRC", Path(__file__).resolve().parents[1] / "modules/shell/zshrc"))
NIX_INIT = Path(os.environ.get("SHELL_NIX_INIT", ZSHRC.with_name("nix-init.zsh")))


@unittest.skipUnless(os.environ.get("SHELL_TEST_NIX_INIT", "true") == "true",
                     "Nix startup fallback is macOS-only")
class NixStartupTests(unittest.TestCase):
    def startup(self, installed):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            profile = root / "nix-daemon.sh"
            if installed:
                binary = root / "bin"
                binary.mkdir()
                nix = binary / "nix"
                nix.write_text('#!/bin/sh\nprintf "nix recovered\\n"\n')
                nix.chmod(0o755)
                profile.write_text(f'export PATH="{binary}:$PATH"\n')
            # Redirect the system-owned installer path into our fixture.
            startup = NIX_INIT.read_text().replace(
                "/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh", str(profile))
            (root / ".zshenv").write_text(startup)
            env = dict(os.environ, HOME=directory, ZDOTDIR=directory, PATH="")
            return subprocess.run(
                [shutil.which("zsh"), "-d", "-c",
                 'if command -v nix >/dev/null; then nix; else print "nix unavailable"; fi'],
                env=env, capture_output=True, text=True,
            )

    def test_startup_recovers_nix_without_system_zshrc_hook(self):
        result = self.startup(installed=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, "nix recovered\n")
        self.assertEqual(result.stderr, "")

    def test_startup_succeeds_without_installer_script(self):
        result = self.startup(installed=False)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, "nix unavailable\n")
        self.assertEqual(result.stderr, "")


class SshTests(unittest.TestCase):
    def dispatch(self, variables, kitten=True):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ("ssh", "kitten") if kitten else ("ssh",):
                script = root / name
                script.write_text(f'#!/bin/sh\nprintf "%s\\n" "{name}" "$@"\n')
                script.chmod(0o755)
            env = os.environ.copy()
            for key in ("TERM", "KITTY_WINDOW_ID", "SSH_CONNECTION", "SSH_TTY", "TERM_PROGRAM"):
                env.pop(key, None)
            env.update(variables)
            env.update(HOME=directory, PATH=directory)
            result = subprocess.run(
                [shutil.which("zsh"), "-f", "-c", 'source "$1"; ssh node1 "argument with spaces"', "test", str(ZSHRC)],
                env=env, capture_output=True, text=True, check=True,
            )
            return result.stdout.splitlines()

    def test_local_kitty(self):
        self.assertEqual(self.dispatch({"TERM": "xterm-kitty", "KITTY_WINDOW_ID": "1"}),
                         ["kitten", "ssh", "node1", "argument with spaces"])

    def test_openssh_fallbacks(self):
        cases = [
            ({"TERM": "xterm-kitty"}, True),
            ({"TERM": "xterm-kitty", "KITTY_WINDOW_ID": "1", "SSH_CONNECTION": "client 1 server 22"}, True),
            ({"TERM": "xterm-kitty", "KITTY_WINDOW_ID": "1", "SSH_TTY": "/dev/pts/1"}, True),
            ({"TERM": "xterm-256color", "KITTY_WINDOW_ID": "1"}, True),
            ({"TERM": "xterm-kitty", "KITTY_WINDOW_ID": "1"}, False),
        ]
        for variables, kitten in cases:
            with self.subTest(variables=variables, kitten=kitten):
                self.assertEqual(self.dispatch(variables, kitten),
                                 ["ssh", "node1", "argument with spaces"])


if __name__ == "__main__":
    unittest.main()

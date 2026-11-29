"""Exercise the default command menu without running maintenance commands."""

import errno
import json
import os
from pathlib import Path
import pty
import shutil
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
SCRIPT = Path(os.environ.get("MENU_SCRIPT", ROOT / "scripts/menu.sh"))
JUSTFILE = Path(os.environ.get("MENU_JUSTFILE", ROOT / "justfile"))
JUST = shutil.which("just")
BASH = shutil.which("bash")

MOCK = f"""#!{sys.executable}
import json, os, sys
tool = os.path.basename(sys.argv[0])
args = sys.argv[1:]
with open(os.environ['MENU_LOG'], 'a') as log:
    log.write(json.dumps([tool, args, os.getcwd()]) + '\\n')
if tool == 'just':
    if args == ['--dump', '--dump-format', 'json']:
        print(open(os.environ['MENU_DUMP']).read())
    elif args == ['--list']:
        print('Available recipes:')
    else:
        sys.exit(int(os.environ.get('RECIPE_STATUS', '0')))
elif args[0] == 'filter':
    choices = sys.stdin.read().splitlines()
    with open(os.environ['MENU_CHOICES'], 'w') as output:
        json.dump(choices, output)
    sys.exit(130) if os.environ.get('CANCEL') == 'filter' else None
    selected = os.environ.get('RECIPE', 'switch')
    print(next(row for row in choices if row.split()[0] == selected))
elif args[0] == 'input':
    sys.exit(130) if os.environ.get('CANCEL') == 'input' else None
    print(os.environ.get('ARGUMENT', 'server'))
elif args[0] == 'confirm':
    sys.exit(1 if os.environ.get('CANCEL') == 'confirm' else 0)
"""


class MenuTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="nix-home-menu-")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.repo = self.root / "repo with spaces"
        (self.repo / "scripts").mkdir(parents=True)
        shutil.copy2(SCRIPT, self.repo / "scripts/menu.sh")
        self.bin = self.root / "bin"
        self.bin.mkdir()
        for tool in ("gum", "just"):
            path = self.bin / tool
            path.write_text(MOCK)
            path.chmod(0o755)
        self.dump = self.root / "recipes.json"
        result = subprocess.run(
            [JUST, "--justfile", str(JUSTFILE), "--dump", "--dump-format", "json"],
            text=True, capture_output=True, check=True,
        )
        self.dump.write_text(result.stdout)
        self.log = self.root / "calls.jsonl"
        self.choices = self.root / "choices.json"
        self.env = dict(os.environ, PATH=f"{self.bin}:{os.environ['PATH']}",
                        MENU_LOG=str(self.log), MENU_DUMP=str(self.dump),
                        MENU_CHOICES=str(self.choices))

    def invoke(self, terminal=True, **env):
        command = [BASH, str(self.repo / "scripts/menu.sh")]
        if not terminal:
            return subprocess.run(command, env=dict(self.env, **env), cwd=self.root,
                                  capture_output=True, text=True, timeout=10)
        master, slave = pty.openpty()
        try:
            result = subprocess.run(command, env=dict(self.env, **env), cwd=self.root,
                                    stdin=slave, stdout=slave, stderr=slave, timeout=10)
        finally:
            os.close(slave)
            os.close(master)
        return result

    def calls(self, tool):
        return [entry[1] for entry in map(json.loads, self.log.read_text().splitlines())
                if entry[0] == tool]

    def executions(self):
        return [args for args in self.calls("just") if args[0] == "--"]

    def test_menu_uses_public_recipes_and_dispatches_from_repo(self):
        recipes = json.loads(self.dump.read_text())
        recipes["recipes"]["hidden"] = dict(recipes["recipes"]["check"],
                                               name="hidden", private=True)
        self.dump.write_text(json.dumps(recipes))
        self.assertEqual(self.invoke().returncode, 0)
        choices = json.loads(self.choices.read_text())
        self.assertEqual(choices[0].split()[0], "switch")
        self.assertNotIn("default", [row.split()[0] for row in choices])
        self.assertNotIn("hidden", [row.split()[0] for row in choices])
        self.assertTrue(any("Evaluate every machine" in row for row in choices))
        self.assertEqual(self.executions(), [["--", "switch"]])
        self.assertTrue(all(entry[2] == str(self.repo)
                            for entry in map(json.loads, self.log.read_text().splitlines())))

    def test_required_argument_is_passed_literally(self):
        argument = 'server with spaces; $(touch should-not-exist)'
        self.assertEqual(self.invoke(RECIPE="bootstrap", ARGUMENT=argument).returncode, 0)
        self.assertEqual(self.executions(), [["--", "bootstrap", argument]])

    def test_cancel_and_empty_required_input_do_not_run_commands(self):
        for settings in ({"CANCEL": "filter"},
                         {"RECIPE": "bootstrap", "CANCEL": "input"},
                         {"RECIPE": "bootstrap", "ARGUMENT": ""},
                         {"RECIPE": "clean", "CANCEL": "confirm"},
                         {"RECIPE": "logout", "CANCEL": "confirm"}):
            with self.subTest(settings=settings):
                self.assertEqual(self.invoke(**settings).returncode, 0)
                self.assertEqual(self.executions(), [])

    def test_confirmed_cleanup_runs_and_preserves_failure(self):
        self.assertEqual(self.invoke(RECIPE="clean", RECIPE_STATUS="7").returncode, 7)
        self.assertEqual(self.executions(), [["--", "clean"]])
        self.assertTrue(any(args[0] == "confirm" for args in self.calls("gum")))

    def test_noninteractive_default_lists_commands(self):
        result = subprocess.run([JUST, "--justfile", str(JUSTFILE)],
                                env=self.env, capture_output=True, text=True, timeout=10)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Available recipes:", result.stdout)
        self.assertEqual(self.calls("gum"), [])
        self.assertEqual(self.calls("just"), [["--list"]])

    def test_missing_gum_lists_commands_in_terminal(self):
        (self.bin / "gum").unlink()
        (self.bin / "dirname").symlink_to(shutil.which("dirname"))
        self.assertEqual(self.invoke(PATH=str(self.bin)).returncode, 0)
        self.assertEqual(self.calls("just"), [["--list"]])


if __name__ == "__main__":
    unittest.main()

"""Run by the starship-prompt-regression check, or directly with jj, git and starship on PATH."""

import os
from pathlib import Path
import re
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
CONFIG = ROOT / "users/maxpw/files/managed/.config/starship.toml"
JJ_PROMPT = ROOT / "modules/terminal/shells/jj-prompt.toml"
ANSI = re.compile(r"\x1b\[[0-9;]*m")


class StarshipPromptTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="starship-prompt-test-")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.repo = self.root / "repo"
        config = self.root / "jj.toml"
        config.write_text(
            '[user]\nname = "Prompt Test"\nemail = "test@example.invalid"\n'
            '[signing]\nbehavior = "drop"\n'
        )
        self.env = {
            key: value for key, value in os.environ.items()
            if not key.startswith(("JJ_", "GIT_", "SSH_", "STARSHIP_"))
        }
        self.env.update(
            JJ_CONFIG=os.pathsep.join([str(config), str(JJ_PROMPT)]),
            STARSHIP_CONFIG=str(CONFIG),
            STARSHIP_SHELL="sh",
            GIT_CONFIG_GLOBAL=os.devnull,
            GIT_CONFIG_NOSYSTEM="1",
        )
        self.run_command("jj", "git", "init", str(self.repo), cwd=self.root)

    def run_command(self, *args, cwd=None):
        result = subprocess.run(
            args, cwd=cwd or self.repo, env=self.env,
            text=True, capture_output=True, timeout=15,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertNotIn("[WARN]", result.stderr)
        self.assertNotIn("[ERROR]", result.stderr)
        return result.stdout

    def module(self, name, cwd=None):
        return ANSI.sub("", self.run_command("starship", "module", name, cwd=cwd))

    def test_nearest_bookmark_and_current_bookmark(self):
        self.run_command("jj", "bookmark", "create", "older")
        self.run_command("jj", "new")
        self.run_command("jj", "bookmark", "create", "feature")
        self.run_command("jj", "new")
        self.run_command("jj", "new")
        output = self.module("custom.jj")
        self.assertIn("↑feature", output)
        self.assertNotIn("older", output)
        nested = self.repo / "nested"
        nested.mkdir()
        self.assertEqual(self.module("custom.jj", nested), output)
        self.run_command("jj", "bookmark", "create", "current")
        output = self.module("custom.jj")
        self.assertIn("current", output)
        self.assertNotIn("↑", output)
        self.assertNotIn("feature", output)

    def test_merge_preserves_both_bookmarked_ancestors(self):
        self.run_command("jj", "bookmark", "create", "base")
        self.run_command("jj", "new")
        self.run_command("jj", "bookmark", "create", "left")
        self.run_command("jj", "new", "base")
        self.run_command("jj", "bookmark", "create", "right")
        self.run_command("jj", "new", "left", "right")
        output = self.module("custom.jj")
        self.assertIn("↑left", output)
        self.assertIn("↑right", output)
        self.assertNotIn("base", output)

    def test_undescribed_only_for_nonempty_changes_and_no_prompt_snapshot(self):
        output = self.module("custom.jj_status")
        self.assertIn("empty", output)
        self.assertNotIn("undescribed", output)
        self.assertNotIn("↑", output)
        (self.repo / "file").write_text("content\n")
        before = self.run_command("jj", "op", "log", "--ignore-working-copy", "--no-graph", "-T", "id")
        self.assertEqual(self.module("custom.jj_status"), output)
        after = self.run_command("jj", "op", "log", "--ignore-working-copy", "--no-graph", "-T", "id")
        self.assertEqual(before, after)
        self.run_command("jj", "status")
        self.assertIn("undescribed", self.module("custom.jj_status"))
        self.assertIn("Δ1 +1 -0", self.module("custom.jj_status"))
        self.run_command("jj", "describe", "-m", "A change description longer than the limit")
        self.assertEqual(
            self.module("custom.jj_status"), ' · Δ1 +1 -0 "A change description lo…"'
        )

    def test_described_empty_and_divergent(self):
        self.run_command("jj", "describe", "-m", "Empty but named")
        self.assertEqual(self.module("custom.jj_status"), ' · empty "Empty but named"')
        self.run_command("jj", "--at-op", "@-", "describe", "-m", "other")
        self.run_command("jj", "status")
        self.assertIn("divergent", self.module("custom.jj_status"))

    def test_conflict_count(self):
        (self.repo / "file").write_text("base\n")
        self.run_command("jj", "new", "-m", "left")
        (self.repo / "file").write_text("left\n")
        self.run_command("jj", "new", "@-", "-m", "right")
        (self.repo / "file").write_text("right\n")
        self.run_command("jj", "new", "subject(left) | subject(right)")
        self.assertIn("conflict:1", self.module("custom.jj_status"))

    def test_nushell_hides_jj_modules(self):
        self.env["STARSHIP_SHELL"] = "nu"
        self.assertEqual(self.module("custom.jj"), "")
        self.assertEqual(self.module("custom.jj_status"), "")
        self.assertEqual(self.module("custom.git"), "")

    def test_git_fallback_and_full_prompt(self):
        self.assertEqual(self.module("custom.git"), "")
        self.assertEqual(self.module("custom.jj", self.root), "")
        self.assertEqual(self.module("custom.git", self.root), "")
        plain = self.root / "git"
        plain.mkdir()
        self.run_command("git", "init", "-b", "feature-git", cwd=plain)
        (plain / "file").write_text("untracked\n")
        self.assertEqual(self.module("custom.jj", plain), "")
        self.assertEqual(
            self.module("custom.git", plain),
            self.module("git_branch", plain) + self.module("git_status", plain),
        )
        self.assertIn("feature-git", self.module("custom.git", plain))
        self.assertIn("?1", self.module("custom.git", plain))
        self.run_command("jj", "bookmark", "create", "feature")
        self.run_command("jj", "new")
        (self.repo / "file").write_text("content\n")
        self.run_command("jj", "status")
        prompt = self.run_command("starship", "prompt")
        self.assertIn("↑feature", prompt)
        self.assertIn("undescribed", prompt)
        self.assertNotIn("HEAD", prompt)

    def test_mocha_colours_and_separators(self):
        identity = self.run_command("starship", "module", "custom.jj")
        status = self.run_command("starship", "module", "custom.jj_status")
        self.assertTrue(ANSI.sub("", identity).startswith(" "))
        self.assertEqual(ANSI.sub("", status), " · empty")
        for colour in ("38;2;203;166;247", "38;2;137;180;250"):
            self.assertIn(colour, identity)
        self.assertIn("38;2;250;179;135", status)
        self.assertEqual(self.module("custom.jj_status", self.root), "")

    def test_hostname_only_over_ssh(self):
        self.assertEqual(self.module("hostname"), "")
        self.env["SSH_CONNECTION"] = "192.0.2.1 12345 192.0.2.2 22"
        hostname = self.module("hostname").strip()
        self.assertTrue(hostname)
        self.assertIn(hostname, self.run_command("starship", "prompt"))


if __name__ == "__main__":
    unittest.main()

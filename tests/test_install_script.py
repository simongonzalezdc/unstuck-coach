"""Installer and packaging contract for the one-line installer (Kanban t_8784a90d).

Runs ``install.sh`` offline against this checkout as the local ``--ref`` source, so no
network is needed. Standard library only; discovered by ``unittest discover -s tests``.
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "install.sh"
README = ROOT / "README.md"
ONE_LINER = (
    "bash <(curl -fsSL "
    "https://raw.githubusercontent.com/simongonzalezdc/unstuck-coach/main/install.sh)"
)

# The four paste sentences Product scored (README :53, :178, :195-196, :206), by a stable
# fragment each; plus the "paste-ready" / "copy-ready" / "pasteable" setup descriptors.
FORBIDDEN_SETUP_FRAGMENTS = (
    "paste `project_instructions.md`",
    "paste the same",
    "add this whole folder as project knowledge",
    "paste-ready",
    "copy-ready",
    "pasteable",
    "load the folder into a claude project",
    "use `coach/project_instructions.md` as the project instruction",
)

# "paste" may survive only as a demo input hint (the user pasting their own messy context
# into the chat), never as a setup step. (file, exact line) pairs:
ALLOWED_PASTE_HINTS = {
    ("landing/index.html", "Paste messy context or any three fragments."),
    ("reference/coaching-protocols.md", "Paste a confusing sentence into a note."),
}
SETUP_SURFACES = (
    "README.md",
    "coach/PROJECT_INSTRUCTIONS.md",
    "coach/START_HERE.md",
    "llms.txt",
    "landing/index.html",
)


def run_installer(*args: str, stdin: str = "", home: Path | None = None) -> subprocess.CompletedProcess[str]:
    env = dict(os.environ)
    if home is not None:
        env["HOME"] = str(home)
    return subprocess.run(
        ["bash", str(SCRIPT), *args],
        input=stdin,
        capture_output=True,
        text=True,
        env=env,
        cwd=str(ROOT),
        timeout=120,
    )


class InstallScriptSyntaxTests(unittest.TestCase):
    def test_install_script_parses(self) -> None:
        proc = subprocess.run(["bash", "-n", str(SCRIPT)], capture_output=True, text=True)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertTrue(os.access(SCRIPT, os.X_OK), "install.sh should be executable")


class InstallScriptBehaviourTests(unittest.TestCase):
    def test_claude_code_host_installs_skill_tree_and_prints_plan(self) -> None:
        with tempfile.TemporaryDirectory() as home, tempfile.TemporaryDirectory() as target_root:
            target = Path(target_root) / "unstuck-coach"
            proc = run_installer("--host", "claude-code", "--dir", str(target), "--ref", str(ROOT), home=Path(home))
            self.assertEqual(proc.returncode, 0, proc.stderr)
            for line in ("host:    claude-code", "source:  local checkout", f"target:  {target}"):
                self.assertIn(line, proc.stdout)
            self.assertTrue((target / "SKILL.md").is_file())
            self.assertEqual((target / "SKILL.md").read_bytes(), (ROOT / "skills/unstuck-coach/SKILL.md").read_bytes())
            for source_dir in ("coach", "reference"):
                expected = sorted(p.relative_to(ROOT) for p in (ROOT / source_dir).rglob("*") if p.is_file())
                installed = sorted(p.relative_to(target) for p in (target / source_dir).rglob("*") if p.is_file())
                self.assertEqual(installed, expected)
                for rel in expected:
                    self.assertEqual((target / rel).read_bytes(), (ROOT / rel).read_bytes(), rel)

    def test_default_destination_is_claude_code_personal_skill(self) -> None:
        with tempfile.TemporaryDirectory() as home:
            proc = run_installer("--host", "claude-code", "--ref", str(ROOT), home=Path(home))
            self.assertEqual(proc.returncode, 0, proc.stderr)
            skill = Path(home) / ".claude" / "skills" / "unstuck-coach" / "SKILL.md"
            self.assertTrue(skill.is_file())

    def test_rerun_replaces_the_one_skill_and_says_so(self) -> None:
        with tempfile.TemporaryDirectory() as home, tempfile.TemporaryDirectory() as target_root:
            target = Path(target_root) / "unstuck-coach"
            first = run_installer("--host", "claude-code", "--dir", str(target), "--ref", str(ROOT), home=Path(home))
            self.assertEqual(first.returncode, 0, first.stderr)
            self.assertNotIn("Replaced the earlier install", first.stdout)
            (target / "coach" / "identity.md").write_text("stale", encoding="utf-8")
            second = run_installer("--host", "claude-code", "--dir", str(target), "--ref", str(ROOT), home=Path(home))
            self.assertEqual(second.returncode, 0, second.stderr)
            self.assertIn("Replaced the earlier install", second.stdout)
            self.assertEqual(
                (target / "coach" / "identity.md").read_bytes(),
                (ROOT / "coach" / "identity.md").read_bytes(),
            )

    def test_dry_run_writes_nothing(self) -> None:
        with tempfile.TemporaryDirectory() as home, tempfile.TemporaryDirectory() as target_root:
            target = Path(target_root) / "unstuck-coach"
            proc = run_installer("--host", "claude-code", "--dir", str(target), "--ref", str(ROOT), "--dry-run", home=Path(home))
            self.assertEqual(proc.returncode, 0, proc.stderr)
            self.assertIn("Plan:", proc.stdout)
            self.assertIn("Dry run: nothing was written.", proc.stdout)
            self.assertFalse(target.exists())
            self.assertEqual(sorted(os.listdir(Path(home))), [])

    def test_question_default_on_enter_is_claude_code(self) -> None:
        with tempfile.TemporaryDirectory() as home, tempfile.TemporaryDirectory() as target_root:
            target = Path(target_root) / "unstuck-coach"
            proc = run_installer("--dir", str(target), "--ref", str(ROOT), stdin="\n", home=Path(home))
            self.assertEqual(proc.returncode, 0, proc.stderr)
            self.assertIn("Load the coach into which host? [claude-code / hermes / codex / folder, default: claude-code]", proc.stderr)
            self.assertIn("host:    claude-code", proc.stdout)
            self.assertTrue((target / "SKILL.md").is_file())

    def test_folder_host_copies_checkout_and_prints_codex_line(self) -> None:
        with tempfile.TemporaryDirectory() as home, tempfile.TemporaryDirectory() as target_root:
            target = Path(target_root) / "unstuck-coach"
            proc = run_installer("--host", "codex", "--dir", str(target), "--ref", str(ROOT), home=Path(home))
            self.assertEqual(proc.returncode, 0, proc.stderr)
            self.assertTrue((target / "skills/unstuck-coach/SKILL.md").is_file())
            self.assertIn('codex -C ' + str(target) + ' "I need a coach to get started on this."', proc.stdout)

    def test_unknown_host_and_unsafe_destination_are_refused_by_name(self) -> None:
        with tempfile.TemporaryDirectory() as home:
            bad_host = run_installer("--host", "vim", "--ref", str(ROOT), "--dry-run", home=Path(home))
            self.assertEqual(bad_host.returncode, 2)
            self.assertIn("step failed: choose a host", bad_host.stderr)
            unsafe = run_installer("--host", "claude-code", "--dir", home, "--ref", str(ROOT), "--dry-run", home=Path(home))
            self.assertEqual(unsafe.returncode, 2)
            self.assertIn("step failed: choose the destination", unsafe.stderr)
            hermes_local = run_installer("--host", "hermes", "--ref", str(ROOT), "--dry-run", home=Path(home))
            self.assertEqual(hermes_local.returncode, 2)
            self.assertIn("needs a published commit", hermes_local.stderr)


class PackagingContractTests(unittest.TestCase):
    def test_plugin_manifest_skill_and_agents_md(self) -> None:
        manifest = json.loads((ROOT / "plugin.json").read_text(encoding="utf-8"))
        self.assertEqual(manifest["$schema"], "https://agent-plugins.org/schemas/1.0.0/plugin.schema.json")
        self.assertEqual(manifest["name"], "unstuck-coach")
        self.assertIsNotNone(re.match(r"^(?!.*(?:--|\.\.))[a-z0-9](?:[a-z0-9.-]*[a-z0-9])?$", manifest["name"]))
        skill_md = ROOT / "skills" / manifest["name"] / "SKILL.md"
        self.assertTrue(skill_md.is_file())
        text = skill_md.read_text(encoding="utf-8")
        frontmatter = text.split("---", 2)[1]
        self.assertIn("name: unstuck-coach", frontmatter)
        description = re.search(r"^description: (.+)$", frontmatter, re.M)
        self.assertIsNotNone(description)
        self.assertLessEqual(len(description.group(1)), 1024)
        # One source: AGENTS.md is the skill body without the frontmatter.
        agents_md = ROOT / "AGENTS.md"
        self.assertTrue(agents_md.is_file(), "AGENTS.md (the Codex / AI IDE entrypoint) must exist at the repo root")
        body = text.split("---", 2)[2].lstrip("\n")
        self.assertEqual(agents_md.read_text(encoding="utf-8"), body)

    def test_readme_has_no_paste_setup_and_has_the_one_liner(self) -> None:
        readme = README.read_text(encoding="utf-8")
        self.assertIn(ONE_LINER, readme)
        lowered = readme.lower()
        for fragment in FORBIDDEN_SETUP_FRAGMENTS:
            self.assertNotIn(fragment, lowered, fragment)
        self.assertIn("claude.ai projects (the web app) has no install mechanism", lowered)

    def test_no_setup_surface_tells_anyone_to_paste_the_coach(self) -> None:
        for rel in SETUP_SURFACES:
            text = (ROOT / rel).read_text(encoding="utf-8")
            for number, line in enumerate(text.splitlines(), start=1):
                if "paste" not in line.lower():
                    continue
                if any(hint in line for (surface, hint) in ALLOWED_PASTE_HINTS if surface == rel):
                    continue
                # "nothing to paste" / "nothing is pasted" names the absence of a paste step; that is the fix, not a setup step.
                self.assertRegex(line.lower(), r"nothing.*past", f"{rel}:{number}: {line.strip()}")


if __name__ == "__main__":
    unittest.main()

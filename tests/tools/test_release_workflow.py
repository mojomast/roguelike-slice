"""Static contract tests for the live Windows release workflow (.github/workflows/release.yml)."""

from pathlib import Path
import re
import unittest

REPO_ROOT = Path(__file__).resolve().parents[2]
DRAFT_WORKFLOW_PATH = REPO_ROOT / "tools" / "release" / "release.yml.draft"
LIVE_WORKFLOW_PATH = REPO_ROOT / ".github" / "workflows" / "release.yml"
GODOT_VERSION_PATH = REPO_ROOT / "tools" / "godot_version.txt"

EXPORT_CMD = r"powershell -ExecutionPolicy Bypass -File tools\export.ps1"
EXE_REL_PATH = r"build\ShottyPewPew2.exe"
SMOKE_RUN_CMD = (
    r"build\ShottyPewPew2.exe --headless --quit-after 120 -- --autoplay --seed=7"
)
GODOT_RELEASES_BASE_URL = (
    "https://github.com/godotengine/godot-builds/releases/download/"
)
FORBIDDEN_SIGNING_PATTERN = re.compile(
    r"\b(signtool|codesign|osslsigncode|pfx|signing_key|cert_password)\b",
    re.IGNORECASE,
)


def _extract_top_level_block(text: str, key: str) -> str:
    """Return the indented block under a top-level YAML key."""
    lines = text.splitlines()
    start_idx = None
    header_re = re.compile(rf"^{re.escape(key)}:\s*$")
    for idx, line in enumerate(lines):
        if header_re.match(line):
            start_idx = idx + 1
            break
    if start_idx is None:
        return ""
    block_lines = []
    for line in lines[start_idx:]:
        if line and not line.startswith((" ", "\t", "#")):
            break
        block_lines.append(line)
    return "\n".join(block_lines)


class ReleaseWorkflowTest(unittest.TestCase):
    """Validate .github/workflows/release.yml against the REL-1 requirements."""

    @classmethod
    def setUpClass(cls) -> None:
        cls.workflow_text = LIVE_WORKFLOW_PATH.read_text(encoding="utf-8")
        cls.pinned_version = GODOT_VERSION_PATH.read_text(encoding="utf-8").strip()

    def test_triggers_on_v_tags(self) -> None:
        self.assertTrue(
            LIVE_WORKFLOW_PATH.is_file(),
            "Release workflow must be live at .github/workflows/release.yml.",
        )
        self.assertFalse(
            DRAFT_WORKFLOW_PATH.exists(),
            "The old draft at tools/release/release.yml.draft must be gone (one source of truth).",
        )
        on_block = _extract_top_level_block(self.workflow_text, "on")
        self.assertTrue(on_block, "Workflow must define a top-level 'on:' trigger block.")
        self.assertRegex(
            on_block,
            r"(?ms)^\s+push:\s*\n\s+tags:\s*\n\s+-\s*['\"]?v\*['\"]?\s*$",
            "Workflow must trigger on push of tags matching v*.",
        )
        self.assertRegex(
            on_block,
            r"(?m)^\s+workflow_dispatch:\s*$",
            "Workflow must also support workflow_dispatch.",
        )

    def test_runs_on_windows(self) -> None:
        self.assertRegex(
            self.workflow_text,
            r"(?m)^\s+runs-on:\s*windows-latest\s*$",
            "Release job must run on windows-latest.",
        )
        uses_refs = re.findall(r"(?m)^\s*-?\s*uses:\s*([^\s#]+)", self.workflow_text)
        self.assertTrue(uses_refs, "Workflow must use at least one GitHub Action.")
        for ref in uses_refs:
            self.assertRegex(
                ref,
                r"^[\w.-]+/[\w.-]+@v\d+$",
                f"Action '{ref}' must be pinned to a major version (e.g. @v5).",
            )

    def test_downloads_pinned_godot_version(self) -> None:
        self.assertTrue(
            self.pinned_version,
            "tools/godot_version.txt must contain a non-empty pinned version.",
        )
        template_folder = self.pinned_version.replace("-", ".")
        self.assertIn(
            "tools/godot_version.txt",
            self.workflow_text,
            "Workflow must read the Godot version from tools/godot_version.txt.",
        )
        self.assertNotIn(
            self.pinned_version,
            self.workflow_text,
            "Workflow must not hardcode the pinned Godot version string.",
        )
        self.assertNotIn(
            template_folder,
            self.workflow_text,
            "Workflow must not hardcode the derived export template version folder.",
        )
        self.assertIn(
            GODOT_RELEASES_BASE_URL,
            self.workflow_text,
            "Workflow must download Godot artifacts from godotengine/godot-builds releases.",
        )
        self.assertRegex(
            self.workflow_text,
            r"Godot_v\$\{[^}]+\}_win64\.exe\.zip",
            "Workflow must download the pinned win64 Godot editor archive.",
        )
        self.assertRegex(
            self.workflow_text,
            r"Godot_v\$\{[^}]+\}_export_templates\.tpz",
            "Workflow must download the pinned Godot export templates .tpz.",
        )
        self.assertIn(
            "$env:APPDATA",
            self.workflow_text,
            "Workflow must install export templates into %APPDATA%.",
        )
        self.assertIn(
            r"Godot\export_templates",
            self.workflow_text,
            "Workflow must install export templates under Godot\\export_templates.",
        )

    def test_smoke_run_and_exe_check(self) -> None:
        self.assertIn(
            EXPORT_CMD,
            self.workflow_text,
            f"Workflow must invoke '{EXPORT_CMD}'.",
        )
        self.assertRegex(
            self.workflow_text,
            r"Test-Path\s+['\"]?" + re.escape(EXE_REL_PATH) + r"['\"]?",
            f"Workflow must assert that {EXE_REL_PATH} exists.",
        )
        self.assertIn(
            SMOKE_RUN_CMD,
            self.workflow_text,
            f"Workflow must smoke-run '{SMOKE_RUN_CMD}'.",
        )
        self.assertRegex(
            self.workflow_text,
            r"\$LASTEXITCODE\s+-ne\s+0",
            "Workflow must fail when the smoke run exits non-zero.",
        )
        self.assertIn(
            "Compress-Archive",
            self.workflow_text,
            "Workflow must zip the exported executable.",
        )
        self.assertRegex(
            self.workflow_text,
            r"softprops/action-gh-release@v\d+|gh release upload",
            "Workflow must attach the zip to the GitHub release.",
        )

    def test_no_secrets_beyond_github_token(self) -> None:
        secret_refs = re.findall(r"secrets\.([A-Za-z0-9_]+)", self.workflow_text)
        self.assertTrue(
            secret_refs,
            "Workflow should reference secrets.GITHUB_TOKEN for release upload.",
        )
        disallowed = [name for name in secret_refs if name != "GITHUB_TOKEN"]
        self.assertEqual(
            disallowed,
            [],
            f"Workflow must not reference secrets other than GITHUB_TOKEN: {disallowed}",
        )
        perms_block = _extract_top_level_block(self.workflow_text, "permissions")
        self.assertTrue(
            perms_block,
            "Workflow must declare an explicit top-level permissions block.",
        )
        perm_entries = re.findall(
            r"(?m)^\s+([a-z-]+):\s*([a-z]+)\s*$", perms_block
        )
        self.assertEqual(
            perm_entries,
            [("contents", "write")],
            f"Permissions must be contents: write only, got {perm_entries}.",
        )
        self.assertIsNone(
            FORBIDDEN_SIGNING_PATTERN.search(self.workflow_text),
            "Workflow must not include code-signing steps or signing secrets.",
        )


if __name__ == "__main__":
    unittest.main()

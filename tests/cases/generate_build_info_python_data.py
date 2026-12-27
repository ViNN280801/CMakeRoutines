"""Focused checks for the Build Info collectors and serializers."""

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "utils"))
import GenerateBuildInfo as info


class ReportTests(unittest.TestCase):
    def test_git_origin_excludes_user_info_and_query(self):
        def run(command, **kwargs):
            self.assertNotIn("GIT_DIR", kwargs["env"])
            self.assertNotIn("GIT_WORK_TREE", kwargs["env"])
            values = {
                ("rev-parse", "--show-toplevel"): ".",
                ("remote", "get-url", "origin"): "https://user@example.invalid/repo.git?ref=main#tag",
            }
            value = values.get(tuple(command[1:]))
            return subprocess.CompletedProcess(command, int(value is None), value or "failed")

        with tempfile.TemporaryDirectory() as source, patch.object(
            info.shutil, "which", return_value="git"
        ), patch.object(subprocess, "run", side_effect=run), patch.dict(
            "os.environ", GIT_DIR="other", GIT_WORK_TREE="other"
        ):
            git = info.collect_git_info(source)
        self.assertEqual(git["origin_url"], "https://example.invalid/repo.git")
        self.assertEqual(git["commit_hash"], "unknown")


if __name__ == "__main__":
    unittest.main()

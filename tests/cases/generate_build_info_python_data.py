"""Focused checks for the Build Info collectors and serializers."""

import configparser
import hashlib
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "utils"))
import GenerateBuildInfo as info


class ReportTests(unittest.TestCase):
    def test_archive_skips_git_discovery(self):
        with tempfile.TemporaryDirectory() as source, patch.object(
            info.shutil, "which", return_value="git"
        ), patch.object(subprocess, "run") as run:
            unavailable = info.collect_git_info(source, require_root=True)
            run.assert_not_called()
        self.assertEqual(unavailable, {"available": False, "reason": "not a git repository"})

    def test_root_check_stops_before_reading_a_different_repository(self):
        with tempfile.TemporaryDirectory() as parent, patch.object(info.shutil, "which", return_value="git"):
            source = Path(parent) / "child"
            (source / ".git").mkdir(parents=True)
            with patch.object(subprocess, "run", return_value=subprocess.CompletedProcess(
                    ["git"], 0, parent)) as run:
                unavailable = info.collect_git_info(str(source), require_root=True)
            self.assertEqual(run.call_count, 1)
            self.assertFalse(unavailable["available"])

    def test_strict_gitfile_uses_superproject_to_identify_submodules(self):
        with tempfile.TemporaryDirectory() as parent, patch.object(info.shutil, "which", return_value="git"):
            source = Path(parent) / "linked tree"
            source.mkdir()
            (source / ".git").write_text("gitdir: ../repository\n", encoding="utf-8")
            for superproject in ("", parent):
                replies = {
                    ("rev-parse", "--show-toplevel"): str(source),
                    ("rev-parse", "--show-superproject-working-tree"): superproject,
                }

                def run(command, **kwargs):
                    return subprocess.CompletedProcess(command, 0, replies.get(tuple(command[1:]), ""))

                with self.subTest(superproject=superproject), patch.object(subprocess, "run", side_effect=run):
                    git = info.collect_git_info(str(source), require_root=True)
                    self.assertIs(git["is_submodule"], bool(superproject))

    def test_report_honors_both_root_requests_and_keeps_discovery_by_default(self):
        with patch.object(info, "collect_git_info", return_value={}) as collect:
            for option, context, expected in (
                ({}, {}, False),
                ({"require_git_root": True}, {}, True),
                ({}, {"require_git_root": True}, True),
            ):
                with self.subTest(option=option, context=context):
                    info.build_report(dict(context, source_dir="source"), None, None, **option)
                    collect.assert_called_with("source", require_root=expected)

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

    def test_binary_metadata(self):
        with tempfile.TemporaryDirectory() as directory:
            binary = Path(directory) / "sample"
            content = b"a" * 1536
            binary.write_bytes(content)
            report = info.collect_binary_info(str(binary))
            self.assertEqual(report["size_human"], "1.5 KB")
            self.assertEqual(report["sha256"], hashlib.sha256(content).hexdigest())
            self.assertEqual(report["sha512"], hashlib.sha512(content).hexdigest())
            self.assertFalse(info.collect_binary_info(directory)["available"])

    def test_text_matches_last_configuration_directory(self):
        config = info._infer_build_type_from_binary_path("Release/out/debug/app")
        self.assertEqual(config, "Debug")
        report = {
            "cmake": {"build_type": "debug"},
            "optimization": {"applied": {"Debug": "-O0", "Debug (C)": "-O1", "Release": "-O2"}},
        }
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "report.txt"
            info.write_txt(report, str(output))
            text = output.read_text(encoding="utf-8")
        self.assertIn("Applied Level (Debug)", text)
        self.assertIn("Applied Level (Debug (C))", text)
        self.assertNotIn("Applied Level (Release)", text)

    def test_ini_keeps_long_option(self):
        value = "x" * 999 + "%y"
        report = {"meta": {"generated_at": ""}, "target": {"compile_options": [value]}}
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "report.ini"
            info.write_ini(report, str(output))
            cfg = configparser.ConfigParser()
            cfg.read(output, encoding="utf-8")
        self.assertEqual(cfg["target.compile_options"]["item_0"], value)

    def test_yaml_fallback_preserves_types_and_control_characters(self):
        data = {"empty": [], "map": {}, "items": ['one\ntwo', 'a\tb']}
        text = info._yaml_fallback(data)
        self.assertIn(": []", text)
        self.assertIn(": {}", text)
        self.assertIn(json.dumps(data["items"][0]), text)
        self.assertIn(json.dumps(data["items"][1]), text)


if __name__ == "__main__":
    unittest.main()

import hashlib
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import prerelease as rel


class ReleaseTest(unittest.TestCase):
    tag = "v0.1.0-alpha.3"
    sha = "a" * 40

    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.dist = Path(temp.name)
        for name in rel.PACKAGES:
            package = self.dist / name
            package.write_bytes(name.encode())
            digest = hashlib.sha256(package.read_bytes()).hexdigest()
            (self.dist / (name + ".sha256")).write_text(f"{digest}  {name}\n")
        files = rel.inventory(self.dist)
        self.assets = [dict(name=name, size=size, digest=digest, state="uploaded",
                            uploader=dict(login=rel.OWNER))
                       for name, (size, digest) in files.items()]

    def test_dispatch(self):
        env = dict(GITHUB_REPOSITORY=rel.REPO, GITHUB_REF="refs/heads/main",
                   GITHUB_EVENT_NAME="workflow_dispatch", GITHUB_ACTOR=rel.OWNER,
                   GITHUB_TRIGGERING_ACTOR=rel.OWNER, RELEASE_TAG=self.tag)
        manifest = "version: 0.1.0+3\n"
        self.assertEqual(rel.check_request(env, manifest), self.tag)
        for key in env:
            with self.subTest(key=key), self.assertRaises(SystemExit):
                rel.check_request({**env, key: "other"}, manifest)
        with self.assertRaises(SystemExit):
            rel.check_request(env, "version: 0.1.0+4")

    def test_corrupted_or_unexpected_file(self):
        for path in self.dist.iterdir():
            data = path.read_bytes()
            path.write_bytes(b"bad")
            with self.assertRaises(SystemExit):
                rel.inventory(self.dist)
            path.write_bytes(data)
        (self.dist / "extra").touch()
        with self.assertRaises(SystemExit):
            rel.inventory(self.dist)

    def simulate(self, login=rel.OWNER, existing=False):
        release = dict(id=5, author=dict(login=rel.OWNER), tag_name=self.tag,
                       target_commitish=self.sha, draft=True, prerelease=True,
                       html_url="simulated", assets=[])
        self.published = False

        def api(path, *args):
            if path == "user":
                return dict(login=login)
            if "/git/ref/" in path:
                return dict(object=dict(sha=self.sha))
            if "/matching-refs/" in path:
                return [dict(ref="refs/tags/" + self.tag)] if existing else []
            if "PATCH" in args:
                self.published = True
                release["draft"] = False
            return release

        def gh(*args):
            if args[0] == "release":
                self.assertEqual(args[1], "upload")
                self.assertEqual(len(args[5:]), 4)
                release["assets"] = self.assets
            return ""

        with patch.dict(os.environ, GH_TOKEN="mock", GITHUB_RUN_ID="42"), \
                patch.object(rel, "api", api), patch.object(rel, "gh", gh):
            rel.publish(self.tag, self.sha, self.dist)

    def test_verified_release(self):
        self.simulate()
        self.assertTrue(self.published)

    def test_identity_and_tag(self):
        for options in [dict(login="other"), dict(existing=True)]:
            with self.assertRaises(SystemExit):
                self.simulate(**options)
            self.assertFalse(self.published)

    def test_reject_remote_changes_before_publishing(self):
        for field, value in [("size", 0), ("digest", "wrong"), ("state", "new"),
                             ("uploader", dict(login="other"))]:
            with patch.dict(self.assets[0], {field: value}), self.assertRaises(SystemExit):
                self.simulate()
            self.assertFalse(self.published)
        self.assets.pop()
        with self.assertRaises(SystemExit):
            self.simulate()
        self.assertFalse(self.published)

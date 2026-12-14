import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]


class BuildEntrypointTest(unittest.TestCase):
    def test_build_and_setup_entrypoints_can_be_invoked_directly(self):
        for script in (
            "init.sh",
            "scripts/build.sh",
            "scripts/check.sh",
            "scripts/test-build-host.sh",
            "scripts/iso.sh",
            "scripts/test.sh",
        ):
            with self.subTest(script=script):
                self.assertTrue(os.access(ROOT / script, os.X_OK), f"{script} debe tener modo ejecutable en Git")

    def test_build_and_iso_use_a_shared_lock_outside_work(self):
        build = (ROOT / "scripts/build.sh").read_text(encoding="utf-8")
        iso = (ROOT / "scripts/iso.sh").read_text(encoding="utf-8")
        helper = (ROOT / "scripts/lib/lock.sh").read_text(encoding="utf-8")
        self.assertIn('source=scripts/lib/lock.sh', build)
        self.assertIn('source=scripts/lib/lock.sh', iso)
        self.assertIn('dylanos_acquire_build_lock "$ROOT"', build)
        self.assertIn('dylanos_acquire_build_lock "$ROOT"', iso)
        self.assertIn('${TMPDIR:-/tmp}/dylanos-build-', helper)
        self.assertIn('exec 9< "$lock_file"', helper)
        self.assertNotIn('"$WORK/build.lock"', build + iso)

    def test_build_exits_after_privileged_phase_returns(self):
        build = (ROOT / "scripts/build.sh").read_text(encoding="utf-8")
        launch = '    sudo unshare --mount --propagation private bash "$0" --inside \\\n        "--jobs=$BUILD_JOBS" "--installer-dist=$INSTALLER_TMP/dist" \\\n        "--version=$VERSION" "--browser-artifact=$BROWSER_ARTIFACT" "$@"\n'
        self.assertIn(launch + "    exit $?\nfi\n", build)

    def test_release_workflows_generate_the_required_browser_candidate(self):
        for workflow in ("build.yml", "release.yml"):
            content = (ROOT / ".github/workflows" / workflow).read_text(encoding="utf-8")
            self.assertIn("npm ci", content)
            self.assertIn("npm run build:linux -- candidate", content)
            self.assertIn("npm run bootstrap:dylanos", content)
            self.assertIn("DYLANOS_BROWSER_ARTIFACT", content)

    def test_browser_artifact_option_is_resolved_before_preflight(self):
        build = (ROOT / "scripts/build.sh").read_text(encoding="utf-8")
        option = '--browser-artifact=*) BROWSER_ARTIFACT="${arg#*=}"'
        preflight = 'package_payload.py" verify'
        self.assertIn(option, build)
        self.assertIn(preflight, build)
        self.assertLess(build.index(option), build.index(preflight))

    def test_build_lock_is_shared_and_stored_outside_work(self):
        helper = ROOT / "scripts/lib/lock.sh"
        with tempfile.TemporaryDirectory() as tmp:
            repo = Path(tmp) / "repo"
            (repo / "work").mkdir(parents=True)
            env = {**os.environ, "TMPDIR": tmp}
            holder = subprocess.Popen(
                ["bash", "-c", f'source "{helper}"; dylanos_acquire_build_lock "{repo}"; echo LOCKED; while :; do sleep 1; done'],
                cwd=ROOT,
                env=env,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
            )
            try:
                self.assertEqual("LOCKED", holder.stdout.readline().strip())
                contender = subprocess.run(
                    ["bash", "-c", f'set -e; source "{helper}"; dylanos_acquire_build_lock "{repo}" "build busy"'],
                    cwd=ROOT,
                    env=env,
                    capture_output=True,
                    text=True,
                    check=False,
                )
                self.assertNotEqual(0, contender.returncode)
                self.assertIn("build busy", contender.stderr)
                self.assertEqual([], list((repo / "work").iterdir()))
                self.assertTrue(list(Path(tmp).glob("dylanos-build-*.lock")))
            finally:
                holder.terminate()
                holder.wait(timeout=5)
                if holder.stdout:
                    holder.stdout.close()
                if holder.stderr:
                    holder.stderr.close()

    def test_iot_profile_is_selectable_without_mixing_development_tools(self):
        build = (ROOT / "scripts/build.sh").read_text(encoding="utf-8")
        self.assertIn("--iot)", build)
        self.assertIn("PROFILE=iot", build)
        self.assertIn("iot) groups+=(iot)", build)
        self.assertIn("development) groups+=(development)", build)
        self.assertIn("systemctl --root=/ disable mosquitto.service", build)
        self.assertIn("etc/dylanos-profile", build)
        self.assertIn("PROFILE=\"$PROFILE\"", build)
        self.assertIn("--minimal|--iot", build)

    def test_resume_rejects_unknown_or_mismatched_package_profile(self):
        helper = ROOT / "scripts/lib/profile.sh"
        self.assertTrue(helper.is_file())
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            chroot = root / "chroot"
            marker = chroot / "etc/dylanos-profile"
            marker.parent.mkdir(parents=True)
            marker.write_text("iot\n", encoding="utf-8")
            work_profile = root / "profile"
            work_profile.write_text("iot\n", encoding="utf-8")
            env = {**os.environ, "CHROOT": str(chroot), "PROFILE_FILE": str(work_profile), "HELPER": str(helper)}
            command = 'source "$HELPER"; validate_dylanos_resume_profile "$CHROOT" iot "$PROFILE_FILE"'
            accepted = subprocess.run(["bash", "-c", command], env=env, capture_output=True, text=True)
            self.assertEqual(0, accepted.returncode, accepted.stderr)
            rejected = subprocess.run(
                ["bash", "-c", 'source "$HELPER"; validate_dylanos_resume_profile "$CHROOT" development "$PROFILE_FILE"'],
                env=env, capture_output=True, text=True,
            )
            self.assertNotEqual(0, rejected.returncode)
            self.assertIn("Conservé el chroot", rejected.stderr)
            self.assertTrue(marker.is_file())
            # A failed package-install/build can still resume when the intended
            # profile was recorded up front; resume validates, never deletes it.
            self.assertEqual("iot\n", work_profile.read_text(encoding="utf-8"))
            work_profile.unlink()
            missing = subprocess.run(["bash", "-c", command], env=env, capture_output=True, text=True)
            self.assertNotEqual(0, missing.returncode)
            self.assertTrue(marker.is_file())
        build = (ROOT / "scripts/build.sh").read_text(encoding="utf-8")
        self.assertIn("validate_dylanos_resume_profile", build)
        self.assertIn("$PROFILE\" > \"$WORK/profile\"", build)
        self.assertIn("$PROFILE\" > \"$CHROOT/etc/dylanos-profile\"", build)
        self.assertLess(build.index('debootstrap --force-check-gpg'), build.index('"$CHROOT/etc/dylanos-profile"'))
        self.assertLess(build.index('"$CHROOT/etc/dylanos-profile"'), build.index('apt-get -o Acquire::Retries=3 update'))

    def test_docker_builder_supports_plugin_and_standalone_compose_v2(self):
        init = (ROOT / "init.sh").read_text(encoding="utf-8")
        dockerfile = (ROOT / "Dockerfile").read_text(encoding="utf-8")
        self.assertIn("scripts/docker-compose.sh", init)
        self.assertIn("dylanos_docker_compose_available", init)
        self.assertIn("run_compose build builder", init)
        self.assertIn('! command -v docker', init)
        self.assertIn("COPY scripts/docker-compose.sh ./scripts/docker-compose.sh", dockerfile)

    def test_iso_preserves_tmpdir_when_escalating(self):
        iso = (ROOT / "scripts/iso.sh").read_text(encoding="utf-8")
        self.assertIn('TMPDIR="${TMPDIR:-/tmp}"', iso)

    def test_build_lock_can_open_existing_read_only_root_style_file(self):
        helper = ROOT / "scripts/lib/lock.sh"
        with tempfile.TemporaryDirectory() as tmp:
            repo = Path(tmp) / "repo"
            repo.mkdir()
            env = {**os.environ, "TMPDIR": tmp}
            key = subprocess.check_output(["sha256sum"], input=str(repo).encode()).decode().split()[0][:24]
            lock_file = Path(tmp) / f"dylanos-build-{key}.lock"
            lock_file.write_text("created by privileged phase\n", encoding="utf-8")
            lock_file.chmod(0o444)
            result = subprocess.run(
                ["bash", "-c", f'source "{helper}"; dylanos_acquire_build_lock "{repo}"'],
                cwd=ROOT,
                env=env,
                capture_output=True,
                text=True,
                check=False,
            )
            self.assertEqual(0, result.returncode, result.stderr)

    def test_build_repairs_root_owned_work_directory_before_privilege_escalation(self):
        build = (ROOT / "scripts/build.sh").read_text(encoding="utf-8")
        self.assertIn('mkdir -p "$WORK"', build)
        self.assertIn("WORK_OWNER=\"$(stat -c '%u' \"$WORK\")\"", build)
        self.assertIn('[[ "$WORK_OWNER" != "$(id -u)" || ! -w "$WORK" ]]', build)
        self.assertIn('sudo chown "$(id -u):$(id -g)" "$WORK"', build)
        self.assertLess(build.index('sudo chown "$(id -u):$(id -g)" "$WORK"'), build.index('sudo unshare'))

    def test_version_argument_is_validated_before_build_side_effects(self):
        result = subprocess.run(
            ["bash", "scripts/build.sh", "--version=not-a-version"],
            cwd=ROOT,
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(2, result.returncode)
        self.assertIn("Versión DylanOS inválida", result.stderr)
        self.assertNotIn("npm error", result.stdout + result.stderr)

    def test_external_build_rejects_root_before_running_npm(self):
        command = ["bash", "scripts/build.sh"]
        if os.geteuid() != 0:
            if shutil.which("sudo") is None:
                self.skipTest("sudo no está disponible")
            probe = subprocess.run(
                ["sudo", "-n", "true"], capture_output=True, text=True, check=False
            )
            if probe.returncode != 0:
                self.skipTest("sudo sin interacción no está disponible")
            command = ["sudo", "-n", *command]

        result = subprocess.run(
            command,
            cwd=ROOT,
            capture_output=True,
            text=True,
            check=False,
        )

        self.assertEqual(2, result.returncode)
        self.assertIn("No ejecutes scripts/build.sh con sudo", result.stderr)
        self.assertNotIn("npm error", result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()

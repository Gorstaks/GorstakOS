import json
import pathlib
import subprocess
import unittest
import xml.etree.ElementTree as ET

import yaml

ROOT = pathlib.Path(__file__).resolve().parents[1]
ISO = ROOT / "overlay/airootfs"
MODULES = ISO / "usr/share/gorstak-installer/modules"


class ConfigurationTests(unittest.TestCase):
    def test_live_session_defaults(self):
        greetd = ISO / "etc/greetd"
        initial = (greetd / "config.toml").read_text().split("[initial_session]")[1]
        self.assertIn('command = "labwc"', initial)
        startup = (ROOT / "overlay/skel/.config/labwc/autostart").read_text()
        self.assertNotIn("gorstak-update-notify", startup.split('if [ "$USER" != live ]')[0])
        updater = (ISO / "usr/local/bin/gorstak-firmware-update").read_text()
        guard = updater.index("if [[ -d /run/archiso ]]")
        self.assertIn("exit 0", updater[guard:updater.index("fwupdmgr refresh")])

    def test_shell_syntax(self):
        scripts = [ROOT / "build.sh", *ROOT.glob("tests/*.sh")]
        scripts += list((ISO / "usr/local/bin").glob("gorstak-*"))
        scripts += list((ISO / "usr/local/lib").rglob("*.sh"))
        for script in scripts:
            with self.subTest(script=script):
                subprocess.run(["bash", "-n", str(script)], check=True)

    def test_yaml_and_desktop_configs(self):
        files = [ISO / "usr/share/gorstak-installer/settings.conf",
                 *MODULES.glob("*.conf"), *MODULES.glob("*.yaml"),
                 *(ROOT / ".github/workflows").glob("*.yml")]
        for file in files:
            with self.subTest(file=file):
                yaml.safe_load(file.read_text(encoding="utf-8"))
        for file in ROOT.glob("overlay/**/*.xml"):
            ET.parse(file)
        json.loads((ISO / "etc/firefox/policies/policies.json").read_text(encoding="utf-8"))

    def test_network_install_without_bundled_extras(self):
        settings = yaml.safe_load((ISO / "usr/share/gorstak-installer/settings.conf").read_text())
        sequence = [item for section in settings["sequence"] for values in section.values() for item in values]
        self.assertNotIn("netinstall", sequence)
        self.assertNotIn("unpackfs", sequence)
        self.assertLess(sequence.index("pacstrap"), sequence.index("shellprocess@deploy"))
        self.assertFalse((MODULES / "netinstall.yaml").exists())
        base = set(yaml.safe_load((MODULES / "pacstrap.conf").read_text())["basePackages"])
        self.assertFalse({"vlc", "gimp", "chromium", "libreoffice-fresh", "obs-studio",
                          "ollama", "llama-cpp", "samba", "smbclient", "gvfs-smb"} & base)

    def test_installed_system_performance_stack(self):
        base = set(yaml.safe_load((MODULES / "pacstrap.conf").read_text())["basePackages"])
        boosts = {"linux-cachyos", "linux-cachyos-lts", "linux-cachyos-headers",
                  "linux-cachyos-lts-headers", "bcachefs-dkms", "bcachefs-tools",
                  "cachyos-settings", "ananicy-cpp", "cachyos-ananicy-rules", "scx-scheds",
                  "scx-manager", "chwd", "gamemode", "power-profiles-daemon", "irqbalance",
                  "thermald", "zram-generator", "cachyos-v3-mirrorlist", "cachyos-v4-mirrorlist",
                  "ufw", "apparmor", "fwupd", "sbctl", "kernel-modules-hook", "paru"}
        self.assertEqual(set(), boosts - base)
        units = {u["name"] for u in yaml.safe_load((MODULES / "services-systemd.conf").read_text())["units"]}
        self.assertTrue({"ananicy-cpp", "scx_loader", "irqbalance", "ufw", "apparmor",
                         "linux-modules-cleanup"} <= units)
        repos = (ISO / "usr/local/bin/gorstak-live-cpu-repos").read_text()
        for level in ("v3", "v4", "znver4"):
            self.assertIn(level, repos)
        installer = (ISO / "usr/local/bin/gorstak-installer").read_text()
        # The repositories must be switched before the final line launches Calamares.
        self.assertLess(installer.index("gorstak-live-cpu-repos"), installer.rindex("calamares"))

    def test_install_alongside_windows(self):
        partition = yaml.safe_load((MODULES / "partition.conf").read_text())
        self.assertEqual("bcachefs", partition["defaultFileSystemType"])
        grub = yaml.safe_load((MODULES / "grubcfg.conf").read_text())
        self.assertFalse(grub["defaults"]["GRUB_DISABLE_OS_PROBER"])
        live = set()
        for file in ("packages.base", "packages.extra"):
            live.update(line.split("#")[0].strip() for line in (ROOT / "overlay" / file).read_text().splitlines())
        # Calamares needs these to detect and shrink Windows and to create bcachefs.
        self.assertTrue({"os-prober", "ntfs-3g", "ntfsprogs", "bcachefs-tools"} <= live)
        self.assertIn("bcachefs.ko", (ROOT / "build.sh").read_text())
        rule = (ISO / "etc/udev/rules.d/99-gorstak-live-hide-internal.rules").read_text()
        self.assertIn('ENV{UDISKS_IGNORE}="1"', rule)
        self.assertNotIn("udev", (ROOT / "build.sh").read_text().split("for path in")[1].split(";")[0])

    def test_live_and_version(self):
        packages = (ROOT / "overlay/packages.extra").read_text().splitlines()
        names = {line.split("#")[0].strip() for line in packages}
        self.assertTrue({"cachyos-calamares", "firefox", "pamac-aur"} <= names)
        self.assertFalse({"ollama", "ollama-cuda", "ollama-rocm", "llama-cpp"} & names)
        self.assertRegex((ROOT / "VERSION").read_text().strip(), r"^\d+\.\d+\.\d+$")

    def test_hardware_and_live_software_transfer(self):
        settings = yaml.safe_load((ISO / "usr/share/gorstak-installer/settings.conf").read_text())
        sequence = next(section["exec"] for section in settings["sequence"] if "exec" in section)
        self.assertLess(sequence.index("shellprocess@preflight"), sequence.index("partition"))
        self.assertLess(sequence.index("users"), sequence.index("shellprocess@transfer"))
        self.assertLess(sequence.index("shellprocess@hardware"), sequence.index("shellprocess@initramfs"))
        base = set(yaml.safe_load((MODULES / "pacstrap.conf").read_text())["basePackages"])
        live = {line.split("#")[0].strip() for line in (ROOT / "overlay/packages.base").read_text().splitlines()}
        gpu = {"linux-firmware-amdgpu", "linux-firmware-radeon", "linux-firmware-nvidia"}
        self.assertFalse((gpu | {"linux-firmware"}) & (base | live))
        self.assertTrue({"linux-firmware-intel", "linux-firmware-realtek"} <= base & live)
        # Audio and non-network firmware is downloaded during installation only.
        self.assertTrue({"sof-firmware", "linux-firmware-cirrus"} <= base)
        self.assertFalse({"sof-firmware", "linux-firmware-cirrus"} & live)
        extra = {line.split("#")[0].strip() for line in (ROOT / "overlay/packages.extra").read_text().splitlines()}
        self.assertFalse({"pipewire", "bluez", "blueman", "noto-fonts", "papirus-icon-theme",
                          "swaylock", "pacman-contrib"} & extra)
        self.assertFalse({"vulkan-intel", "vulkan-radeon", "vulkan-nouveau"} & base)

    def test_wayland_only_and_optional_live_drivers(self):
        packages = set()
        for file in ("packages.base", "packages.extra"):
            packages.update(line.split("#")[0].strip() for line in (ROOT / "overlay" / file).read_text().splitlines())
        # The live ISO carries a prebuilt bcachefs module, never headers or DKMS.
        optional = {"openbox", "xorg-server", "xorg-xinit", "linux-cachyos-headers",
                    "linux-cachyos-lts", "bcachefs-dkms", "dkms"}
        self.assertFalse(optional & packages)
        base = set(yaml.safe_load((MODULES / "pacstrap.conf").read_text())["basePackages"])
        self.assertFalse({"openbox", "xorg-server", "xorg-xinit"} & base)
        self.assertIn("labwc", packages & base)
        self.assertIn("xorg-xwayland", packages & base)
        for name in ("config.toml", "config.installed.toml"):
            config = (ISO / "etc/greetd" / name).read_text()
            self.assertNotIn("/usr/share/xsessions", config)

    def test_release_branding_matches_version(self):
        version = (ROOT / "VERSION").read_text().strip()
        branding = (ISO / "usr/share/gorstak-installer/branding/gorstakos/branding.desc").read_text()
        self.assertIn(f"version:             {version}", branding)
        self.assertIn(f"Preview {version}", (ROOT / "README.md").read_text())

    def test_transaction_hooks_are_installed_only_on_target(self):
        self.assertFalse(list((ISO / "etc/pacman.d/hooks").glob("*.hook")))
        hooks = ROOT / "overlay/target-hooks"
        self.assertTrue((hooks / "00-gorstak-snapshot.hook").is_file())
        self.assertIn('cp -a "$SRC/overlay/target-hooks"', (ROOT / "build.sh").read_text())


if __name__ == "__main__":
    unittest.main()

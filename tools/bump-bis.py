#!/usr/bin/env python3
"""Raises the patch version and adds patch notes that name the specs whose BiS
lists changed since the last commit. Run by .github/workflows/bis-lists.yml."""
import os, re, subprocess

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
LUA, TOC, LOG = "Destroza_Upgrades/EnchantBiS.lua", "Destroza_Upgrades/Destroza_Upgrades.toc", "CHANGELOG.md"


def specs(text):
    return dict(re.findall(r'\n    \["([A-Z]+ [^"]+)"\] = \{(.*?)\n    \}', text, re.S))


def read(path):
    with open(path, encoding="utf-8", newline="") as f:
        return f.read()


def write(path, text):
    with open(path, "w", encoding="utf-8", newline="") as f:
        f.write(text)


old = specs(subprocess.run(["git", "show", "HEAD:" + LUA], check=True, capture_output=True, text=True).stdout)
new = specs(read(LUA))
changed = sorted(s for s in set(old) | set(new) if old.get(s) != new.get(s))
names = ", ".join(s.split(" ")[0].capitalize() + " " + s.split(" ", 1)[1] for s in changed)

toc = read(TOC)
major, minor, patch = map(int, re.search(r"^## Version: (\d+)\.(\d+)\.(\d+)", toc, re.M).groups())
version = "%d.%d.%d" % (major, minor, patch + 1)
write(TOC, re.sub(r"^## Version: [\d.]+", "## Version: " + version, toc, count=1, flags=re.M))
log = read(LOG)
note = "- BiS lists updated from Destroza Raid Breakdown%s.\n" % (": " + names if names else "")
write(LOG, log.replace("## v", "## v%s\n%s\n## v" % (version, note), 1))
print(version, names)

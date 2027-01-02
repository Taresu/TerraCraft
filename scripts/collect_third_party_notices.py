#!/usr/bin/env python3
"""Write THIRD-PARTY-NOTICES.txt and licenses/ for a PyInstaller --onedir build.

The list comes from what was really bundled: PyInstaller's own .toc files name every
source file it packed, and the build folder shows every native library. Run it with the
Python environment that produced the build. Standard library only.
"""
import argparse
import ast
import importlib.metadata as metadata
import re
import shutil
import sys
from dataclasses import dataclass, field
from pathlib import Path

OWN_PACKAGES = {"guide2achieve"}
NATIVE_SUFFIXES = {".dll", ".pyd", ".so", ".exe"}

# Package wheels that state a license but ship only the commercial text, or none at all.
LICENSE_OVERRIDES = {
    "pyside6": ("LGPL-3.0-only", ["LGPL-3.0.txt", "GPL-3.0.txt"]),
    "pyside6-essentials": ("LGPL-3.0-only", ["LGPL-3.0.txt", "GPL-3.0.txt"]),
    "pyside6-addons": ("LGPL-3.0-only", ["LGPL-3.0.txt", "GPL-3.0.txt"]),
    "pyside6-pdf": ("LGPL-3.0-only", ["LGPL-3.0.txt", "GPL-3.0.txt"]),
    "shiboken6": ("LGPL-3.0-only", ["LGPL-3.0.txt", "GPL-3.0.txt"]),
    "pynput": ("LGPL-3.0-only", ["LGPL-3.0.txt", "GPL-3.0.txt"]),
}


@dataclass
class Native:
    name: str
    license: str
    source: str
    pattern: str
    texts: list = field(default_factory=list)
    files: list = field(default_factory=list)


def native_components():
    # First match wins. Patterns run on the lower-case path relative to the build folder.
    return [
        Native("FFmpeg (built by the Qt project)", "LGPL-2.1-or-later", "https://ffmpeg.org/ and https://download.qt.io/official_releases/QtForPython/",
               r"(^|/)(avcodec|avformat|avutil|swresample|swscale|avfilter|avdevice)-\d+\.dll$", ["LGPL-2.1.txt"]),
        Native("OpenSSL", "Apache-2.0", "https://www.openssl.org/source/", r"(^|/)lib(crypto|ssl)-[^/]*\.dll$", ["python-LICENSE.txt"]),
        Native("SQLite", "Public domain", "https://www.sqlite.org/copyright.html", r"(^|/)sqlite3\.dll$"),
        Native("libffi", "MIT", "https://github.com/libffi/libffi", r"(^|/)libffi-[^/]*\.dll$", ["python-LICENSE.txt"]),
        Native("Mesa llvmpipe software OpenGL (shipped by Qt)", "MIT and others", "https://docs.mesa3d.org/license.html", r"(^|/)opengl32sw\.dll$"),
        Native("Microsoft Visual C++ and Universal C runtime", "Microsoft redistributable terms",
               "https://learn.microsoft.com/cpp/windows/redistributing-visual-cpp-files",
               r"(^|/)(api-ms-win-[^/]*|ucrtbase|msvcp\d+[^/]*|vcruntime\d+[^/]*|concrt\d+[^/]*)\.dll$"),
        Native("Qt for Python (PySide6, Shiboken) and Qt 6", "LGPL-3.0-only", "https://download.qt.io/official_releases/QtForPython/",
               r"((^|/)(qt6[^/]*|pyside6[^/]*|shiboken6[^/]*)\.dll$)|((^|/)(pyside6|shiboken6)/.*\.(dll|pyd)$)", ["LGPL-3.0.txt", "GPL-3.0.txt"]),
        Native("CPython", "PSF-2.0", "https://www.python.org/downloads/source/",
               r"(^|/)(python3\d*\.dll|(_(asyncio|bz2|ctypes|decimal|elementtree|hashlib|lzma|multiprocessing|overlapped|queue|socket|sqlite3|ssl|uuid|wmi|zoneinfo|zstd)|pyexpat|select|unicodedata|winsound)\.pyd)$",
               ["python-LICENSE.txt"]),
    ]


def toc_sources(node):
    """Yield the source path of every (name, source, typecode) entry in a parsed .toc file."""
    if isinstance(node, tuple) and len(node) == 3 and all(isinstance(item, str) for item in node):
        if node[1]:
            yield node[1]
        return
    if isinstance(node, (list, tuple)):
        for item in node:
            yield from toc_sources(item)


def read_tocs(work_dir):
    files = sorted(Path(work_dir).glob("*.toc"))
    if not files:
        raise SystemExit(f"No PyInstaller .toc files in {work_dir}")
    sources = set()
    for path in files:
        sources.update(toc_sources(ast.literal_eval(path.read_text(encoding="utf-8"))))
    return sources


def key(path):
    return str(Path(path).resolve()).replace("\\", "/").lower()


def normalize(name):
    return re.sub(r"[-_.]+", "-", name).lower()


def bundled_distributions(sources):
    wanted = {key(source) for source in sources}
    installed = {}
    owners = {}
    for dist in metadata.distributions():
        name = normalize(dist.metadata["Name"] or "")
        if not name or name in OWN_PACKAGES or name in installed:
            continue
        installed[name] = dist
        for item in dist.files or []:
            path = key(dist.locate_file(item))
            if path in wanted:
                owners.setdefault(path, set()).add(name)
    # Every PySide6 wheel ships the same PySide6/__init__.py. A shared file does not prove that all its
    # packages were bundled, so it only counts when no owner has a file of its own in the build.
    found = {name for names in owners.values() if len(names) == 1 for name in names}
    for names in owners.values():
        if not names & found:
            found |= names
    # The PyInstaller bootloader is always inside the .exe, whatever the .toc files say.
    found |= {"pyinstaller"} & set(installed)
    return {name: installed[name] for name in found}


def license_name(dist):
    name = normalize(dist.metadata["Name"])
    if name in LICENSE_OVERRIDES:
        return LICENSE_OVERRIDES[name][0]
    value = dist.metadata.get("License-Expression") or dist.metadata.get("License") or ""
    value = value.strip().splitlines()[0].strip() if value.strip() else ""
    if not value or value.upper() == "UNKNOWN":
        classifiers = [c.rsplit(" :: ", 1)[-1] for c in dist.metadata.get_all("Classifier") or [] if c.startswith("License ::")]
        value = ", ".join(classifiers)
    return value


def license_files(dist):
    pattern = re.compile(r"(^|/)(licen[cs]e|copying|notice|authors)[^/]*$", re.IGNORECASE)
    for item in dist.files or []:
        posix = str(item).replace("\\", "/")
        if ".dist-info/" in posix and pattern.search(posix) and "commercial" not in posix.lower():
            path = Path(dist.locate_file(item))
            if path.is_file():
                yield path


def python_license():
    for base in (Path(sys.base_prefix), Path(sys.base_prefix) / "share/doc/python", Path(metadata.__file__).resolve().parents[2]):
        for name in ("LICENSE.txt", "LICENSE"):
            if (base / name).is_file():
                return base / name
    return None


def collect(dist_dir, work_dir, texts_dir, gpl_text, python_text=None):
    dist_dir = Path(dist_dir)
    python_text = python_text or python_license()
    if python_text is None:
        raise SystemExit("Could not find the LICENSE file of this Python installation.")

    shared = {"GPL-3.0.txt": Path(gpl_text), "python-LICENSE.txt": Path(python_text)}
    for name in ("LGPL-3.0.txt", "LGPL-2.1.txt"):
        shared[name] = Path(texts_dir) / name
    out = dist_dir / "licenses"
    used = set()

    packages = bundled_distributions(read_tocs(work_dir))
    natives = native_components()
    unknown = []
    package_roots = {normalize(name) for name in packages} | {"cffi"}
    for path in sorted(dist_dir.rglob("*")):
        if not path.is_file() or path.suffix.lower() not in NATIVE_SUFFIXES or path.parent == dist_dir:
            continue
        rel = path.relative_to(dist_dir).as_posix()
        component = next((c for c in natives if re.search(c.pattern, rel.lower())), None)
        if component:
            component.files.append(path.name)
        elif not any(part in package_roots or part.startswith("_cffi_backend") for part in map(str.lower, path.relative_to(dist_dir).parts)):
            unknown.append(rel)

    out.mkdir(exist_ok=True)
    lines = [
        "THIRD-PARTY NOTICES",
        "",
        "This package contains Guide2Achieve (GPL-3.0-only, see LICENSE), modified by TerraCraft to read",
        "tModLoader achievements, together with the third-party software below. The list is generated at",
        "build time from the files that were bundled. License texts are in the licenses folder.",
        "",
        "The complete source of this Guide2Achieve build is attached to the same GitHub release as",
        "Guide2Achieve-tModLoader-source.zip.",
        "",
        "LGPL libraries (Qt, PySide6, Shiboken, FFmpeg, pynput) are used unmodified. Qt, PySide6, Shiboken,",
        "and FFmpeg are separate files in _internal, so you can replace them with your own compatible builds.",
        "Their source is available at the addresses listed here.",
        "",
        "PYTHON PACKAGES",
        "",
    ]
    for name in sorted(packages):
        dist = packages[name]
        copied = []
        for path in license_files(dist):
            target = f"{name}-{path.name}"
            shutil.copyfile(path, out / target)
            copied.append(target)
        texts = list(LICENSE_OVERRIDES.get(name, ("", []))[1])
        used.update(texts)
        value = license_name(dist)
        if not value or not (copied or texts):
            raise SystemExit(f"No license information for bundled package {name}.")
        lines += [f"- {dist.metadata['Name']} {dist.version}", f"  License: {value}",
                  f"  Source: https://pypi.org/project/{name}/{dist.version}/", f"  Texts: {', '.join(texts + copied)}", ""]

    lines += ["NATIVE COMPONENTS", ""]
    for component in natives:
        if not component.files:
            continue
        used.update(component.texts)
        lines += [f"- {component.name}", f"  License: {component.license}", f"  Source or terms: {component.source}",
                  f"  Files: {', '.join(sorted(set(component.files)))}"]
        if component.texts:
            lines.append(f"  Texts: {', '.join(component.texts)}")
        lines.append("")
    lines += ["Qt itself includes other third-party code, listed by the Qt project at",
              "https://doc.qt.io/qt-6/licenses-used-in-qt.html", ""]
    if unknown:
        lines += ["NOT IDENTIFIED", ""] + [f"- {item}" for item in unknown] + [""]

    used.add("GPL-3.0.txt")
    used.add("python-LICENSE.txt")
    for name in sorted(used):
        if not shared[name].is_file():
            raise SystemExit(f"Missing license text: {shared[name]}")
        shutil.copyfile(shared[name], out / name)
    (dist_dir / "THIRD-PARTY-NOTICES.txt").write_text("\n".join(lines), encoding="utf-8", newline="\r\n")
    return sorted(packages), [c.name for c in natives if c.files], unknown


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--dist", required=True, help="PyInstaller --onedir output folder")
    parser.add_argument("--work", required=True, help="PyInstaller work folder with the .toc files")
    parser.add_argument("--texts", required=True, help="folder with LGPL-3.0.txt and LGPL-2.1.txt")
    parser.add_argument("--gpl", required=True, help="GPL-3.0 text")
    args = parser.parse_args()
    packages, natives, unknown = collect(args.dist, args.work, args.texts, args.gpl)
    print("Packages:", ", ".join(packages))
    print("Native components:", "; ".join(natives))
    for item in unknown:
        print(f"::warning::Bundled file without a known license entry: {item}")


if __name__ == "__main__":
    main()

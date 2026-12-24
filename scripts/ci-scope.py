#!/usr/bin/env python3
"""Work out how much of CI a change needs, so a PR that touches one component
does not pay for a validation of the whole Gallery (~30 min of UI tests).

Shared code, anything unknown and anything on `main` falls back to FULL. The
Gallery build and the package tests still run on every PR as the compile safety
net; this only scopes the Gallery UI tests and the registry `verify` step.

    python3 scripts/ci-scope.py --base origin/main [--event pull_request]
        [--files PATH ...] [--github-output "$GITHUB_OUTPUT"]

Outputs (key=value): full, stages, run_ui, ui_only_testing, verify_entries.
Python 3 stdlib only.
"""
import argparse
import fnmatch
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GALLERY = "Examples/VelvetGallery/VelvetGallery/"
UITESTS = "Examples/VelvetGallery/GalleryUITests/"
STAGE_SWIFT = GALLERY + "Stages/Stage.swift"
STAGE_VIEW = GALLERY + "Stages/StageView.swift"
CATALOG = "Sources/VelvetUI/Preview/ComponentCatalog.swift"

# Shared files: a change can alter every stage, so run everything.
FULL_PATTERNS = [
    "Sources/VelvetUI/VelvetUI.swift",
    "Package.swift",
    "Examples/VelvetGallery/project.yml",
    GALLERY + "VelvetGalleryApp.swift",
    GALLERY + "Support/*",
    GALLERY + "Theme/*",
    GALLERY + "Stages/StageContainer.swift",
    GALLERY + "Stages/StageListView.swift",
    UITESTS + "Support/*",
    UITESTS + "StageSmokeTests.swift",
    ".github/workflows/*",
    "scripts/ci-scope.py",
    "scripts/velvet.swift",
]


def git(*args):
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True, check=True).stdout


def read(rel):
    p = ROOT / rel
    return p.read_text() if p.exists() else ""


def is_full_pattern(path):
    # fnmatch's `*` crosses `/`, which is what the `dir/*` patterns want.
    return any(fnmatch.fnmatchcase(path, pat) for pat in FULL_PATTERNS)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--base", default="origin/main")
    ap.add_argument("--event", default="")
    ap.add_argument("--files", nargs="*")
    ap.add_argument("--github-output")
    args = ap.parse_args()

    registry = json.loads(read("registry.json"))
    core_files = set(registry["core"]["files"])
    entries = registry["components"] + registry.get("examples", [])
    by_name = {e["name"]: e for e in entries}
    file_to_entries = {}
    for e in entries:
        for f in e["files"]:
            file_to_entries.setdefault(f, []).append(e["name"])

    # Stage cases and the struct -> stage map come from the app's own sources.
    stage_cases = set()
    in_enum = False
    for line in read(STAGE_SWIFT).splitlines():
        if re.match(r"\s*enum Stage\b", line):
            in_enum = True
        elif in_enum and line.startswith("}"):
            in_enum = False   # the enum ends; later enums aren't stages
        elif in_enum and re.match(r"\s*case\s", line):
            decl = line.split("case", 1)[1].split("=")[0].strip()
            # Only declarations (`case DSButton, DSCard`), never a switch inside
            # the enum (`case .OnboardingFlow: return true`), whose `return` and
            # `true` would otherwise read as stage names.
            if decl.startswith(".") or ":" in decl:
                continue
            stage_cases.update(re.findall(r"\b(\w+)\b", decl))
    struct_to_stage = {m.group(2): m.group(1)
                       for m in re.finditer(r"case \.(\w+):\s*(\w+)\(", read(STAGE_VIEW))}

    full_reasons, notes = [], []
    entries_hit, stages, test_classes = set(), set(), set()
    base_sha = None

    if args.event in ("push", "workflow_dispatch"):
        full_reasons.append(f"event {args.event}: the full suite runs on main")
        changed = []
    elif args.files is not None:
        changed = args.files
    else:
        base_sha = git("merge-base", args.base, "HEAD").strip()
        changed = [l for l in git("diff", "--name-only", base_sha, "HEAD").splitlines() if l]

    def diff_stages(path):
        """Stages named in a Stage.swift/StageView.swift diff (lines + hunk headers)."""
        if base_sha is None:
            return set()
        text = git("diff", "-U0", base_sha, "HEAD", "--", path)
        idents = set()
        for line in text.splitlines():
            if line.startswith("@@"):
                idents.update(re.findall(r"\w+", line.split("@@")[-1]))
            elif line[:1] in "+-" and not line.startswith(("+++", "---")):
                idents.update(re.findall(r"\w+", line[1:]))
        return ({i for i in idents if i in stage_cases}
                | {struct_to_stage[i] for i in idents if i in struct_to_stage})

    for path in changed:
        if path in core_files:
            full_reasons.append(f"{path}: registry core file")
        elif is_full_pattern(path):
            full_reasons.append(f"{path}: shared file")
        elif path == CATALOG:
            notes.append(f"{path}: not in the Gallery, nothing to run")
        elif path in file_to_entries:
            names = file_to_entries[path]
            entries_hit.update(names)
            notes.append(f"{path}: registry entries {', '.join(names)}")
        elif path.startswith("Sources/VelvetUI/") and path.endswith(".swift"):
            full_reasons.append(f"{path}: library file in no registry entry")
        elif path in (STAGE_SWIFT, STAGE_VIEW):
            found = diff_stages(path)
            if found:
                stages.update(found)
                notes.append(f"{path}: diff names stages {', '.join(sorted(found))}")
            else:
                full_reasons.append(f"{path}: could not tell which stages the diff touches")
        elif path.startswith(UITESTS + "Components/") and path.endswith(".swift"):
            m = re.search(r"final class (\w+): XCTestCase", read(path))
            if m:
                test_classes.add(m.group(1))
                notes.append(f"{path}: test class {m.group(1)}")
            elif (ROOT / path).exists():
                full_reasons.append(f"{path}: no XCTestCase class found")
            else:
                notes.append(f"{path}: deleted test file")
        elif path.startswith(GALLERY) and path.endswith(".swift"):
            src = read(path)
            hit = {stage for name, stage in struct_to_stage.items()
                   if re.search(rf"\bstruct {re.escape(name)}\b", src)}
            base = Path(path).stem
            if base in stage_cases:
                hit.add(base)
            if hit:
                stages.update(hit)
                notes.append(f"{path}: stages {', '.join(sorted(hit))}")
            else:
                notes.append(f"{path}: maps to no stage (the iOS job's Gallery build covers it)")
        else:
            notes.append(f"{path}: no UI impact")

    full = bool(full_reasons)

    # Entries touched, plus everything that depends on them (transitively).
    affected = set(entries_hit)
    grew = True
    while grew:
        grew = False
        for e in entries:
            if e["name"] not in affected and affected & set(e.get("dependencies", [])):
                affected.add(e["name"])
                grew = True
    for name in sorted(affected - entries_hit):
        notes.append(f"{name}: depends on a changed entry")
    for name in affected:
        if by_name[name].get("stage") in stage_cases:
            stages.add(by_name[name]["stage"])

    # Component UI tests that launch an affected stage.
    for p in sorted((ROOT / UITESTS / "Components").glob("*.swift")):
        src = p.read_text()
        m = re.search(r"final class (\w+): XCTestCase", src)
        if m and any(f'StageLauncher.launch("{s}"' in src for s in stages):
            test_classes.add(m.group(1))

    only = []
    if stages:
        only.append("-only-testing:GalleryUITests/StageSmokeTests")
    only += [f"-only-testing:GalleryUITests/{c}" for c in sorted(test_classes)]
    run_ui = full or bool(only)
    # `verify` typechecks library code; example entries live in the Gallery.
    verify = sorted(n for n in affected if by_name[n].get("category") != "examples")

    out = {
        "full": str(full).lower(),
        "stages": ",".join(sorted(stages)),
        "run_ui": str(run_ui).lower(),
        "ui_only_testing": "" if full else " ".join(only),
        "verify_entries": "" if full else " ".join(verify),
    }

    print(f"Changed files: {len(changed)}")
    for r in full_reasons:
        print(f"  FULL  {r}")
    for n in notes:
        print(f"  scope {n}")
    print("Result:")
    for k, v in out.items():
        print(f"  {k}={v}")
    if args.github_output:
        with open(args.github_output, "a") as fh:
            fh.writelines(f"{k}={v}\n" for k, v in out.items())


if __name__ == "__main__":
    sys.exit(main())

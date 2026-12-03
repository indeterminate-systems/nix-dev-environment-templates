import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ID = re.compile(r"[0-9]{2}\.[0-9]{2}")
CONFIG = Path(".jd/config.json")


def run(*args, cwd=None, env=None, capture=False):
    return subprocess.run(
        args, cwd=cwd, env=env, text=True, check=True,
        stdout=subprocess.PIPE if capture else None,
    ).stdout


def exists(path):
    return path.exists() or path.is_symlink()


def tree_files(source):
    for path in source.iterdir():
        if path.is_dir() and not path.is_symlink():
            yield from tree_files(path)
        else:
            yield path


def merge(source, target):
    files = [(path, target / path.relative_to(source)) for path in tree_files(source)]
    for _, destination in files:
        relative = destination.relative_to(target)
        if {".git", ".jj"}.intersection(relative.parts):
            raise ValueError(f"Template contains repository metadata at {relative}")
        for parent in destination.parents:
            if parent.is_symlink() or (exists(parent) and not parent.is_dir()):
                raise ValueError(f"Cannot compose through {parent}")
        if exists(destination):
            raise ValueError(f"Template collision at {destination}")
    for origin, destination in files:
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(origin, destination, follow_symlinks=False)


def stage(templates, combined, scoped=False):
    with tempfile.TemporaryDirectory(prefix="jjoshd-template-") as scratch:
        for index, spec in enumerate(templates):
            prefix, separator, ref = spec.partition("::")
            layer = Path(prefix) if separator else Path(".")
            if layer.is_absolute() or ".." in layer.parts or {".git", ".jj"}.intersection(layer.parts):
                raise ValueError(f"Invalid template destination: {layer}")
            if not separator:
                ref = prefix
            if not ref or ref.startswith("-"):
                raise ValueError(f"Invalid template reference: {ref!r}")
            destination = Path(scratch) / str(index)
            destination.mkdir()
            if ref.startswith("yen#"):
                ref = os.environ.get("YEN_TEMPLATES", "github:vic/yen") + ref[3:]
            elif ref.startswith(("./", "../")):
                path, separator, name = ref.partition("#")
                uri_path = Path(path).resolve().as_uri().removeprefix("file://")
                ref = f"path:{uri_path}{separator}{name}"
            run("nix", "flake", "init", "--template", ref, cwd=destination)
            merge(destination, combined / layer)
    if scoped:
        envrc = combined / ".envrc"
        if exists(envrc):
            saved = combined / ".envrc.template"
            if exists(saved):
                raise ValueError(f"Template already supplies {saved.name}")
            envrc.rename(saved)
        merge(Path(os.environ["JJOSHD_SCOPED"]), combined)


def compose(target, templates):
    with tempfile.TemporaryDirectory(prefix="jjoshd-compose-") as scratch:
        combined = Path(scratch)
        stage(templates, combined)
        merge(combined, target.absolute())


def init(root):
    if (root / CONFIG).is_file():
        if not (root / ".jj").is_dir():
            run("jj", "git", "init", "--colocate", cwd=root)
        print(f"JD root: {root}")
        return
    project = root / "10-19 Projects" / "11 Projects"
    index = root / ".jd" / "jdex"
    (index / project.relative_to(root)).mkdir(parents=True, exist_ok=True)
    project.mkdir(parents=True, exist_ok=True)
    if not (root / ".jj").exists():
        run("jj", "git", "init", "--colocate", cwd=root)
    config = {
        "version": 2,
        "systems": [{
            "sys": "P76", "default": True, "title": root.name, "root": str(root),
            "jdex": {"path": str(index)},
        }],
    }
    with (root / CONFIG).open("x") as out:
        json.dump(config, out, indent=2)
        out.write("\n")
    print(f"JD root: {root}")


def jd_root(start):
    for root in (start, *start.parents):
        if (root / CONFIG).is_file():
            return root
    raise ValueError("No .jd/config.json found. Run just init from the monorepo root.")


def jd(root, *args):
    env = os.environ.copy()
    env.pop("JD_HOOK", None)
    env["JD_CONFIG"] = str(root / CONFIG)
    env["JD_AUTOCOMMIT"] = "0"
    return run("jd", *args, cwd=root, env=env, capture=True).strip()


def relative_address(root, path, address):
    if not ID.fullmatch(address):
        raise ValueError(f"Expected an ID such as 11.11, got {address!r}")
    if path != path.resolve() or not path.is_relative_to(root):
        raise ValueError(f"JD returned a path outside the root or through a symlink: {path}")
    parts = path.relative_to(root).parts
    if (
        len(parts) != 3
        or parts[0].split(" ", 1)[0] != f"{address[0]}0-{address[0]}9"
        or parts[1].split(" ", 1)[0] != address[:2]
        or re.split(r"[ ~]", parts[2], maxsplit=1)[0] != address
    ):
        raise ValueError(f"{path} is outside the JD area/category/ID layout for {address}")
    return path.relative_to(root)


def lookup(root, address, expected=None):
    if not ID.fullmatch(address):
        raise ValueError(f"Expected an ID such as 11.11, got {address!r}")
    if expected is not None:
        relative_address(root, expected, address)
        if not expected.is_dir():
            raise ValueError(f"JD directory does not exist: {expected}")
    path = Path(jd(root, address))
    if not path.is_dir():
        raise ValueError(f"JD did not return an existing directory for {address}: {path}")
    relative_address(root, path, address)
    if expected is not None and expected != path:
        raise ValueError(f"JD maps {address} to {path}, not {expected}")
    return path


def provision(root, templates, address=None, category=None, title=None):
    with tempfile.TemporaryDirectory(prefix="jjoshd-provision-") as scratch:
        combined = Path(scratch)
        stage(templates, combined, scoped=True)
        if category is not None:
            if not re.fullmatch(r"[0-9]{2}", category):
                raise ValueError("Expected a two-digit JD category such as 11")
            if title.startswith("-") or any(char in title for char in ("/", "\n", "\r")):
                raise ValueError("Title must be ordinary folder text")
            preview = json.loads(jd(root, "new", "id", category, title, "--json", "--dry-run"))
            relative_address(root, Path(preview["folder"]), preview["id"])
            result = json.loads(jd(root, "new", "id", category, title, "--json"))
            address = result["id"]
            path = Path(result["folder"])
            relative_address(root, path, address)
            print(f"JD allocated {address} at {path}", flush=True)
            lookup(root, address, expected=path)
        else:
            path = lookup(root, address)
        merge(combined, path)
        print(path)


def check(root, directory, yen):
    address = re.split(r"[ ~]", directory.name, maxsplit=1)[0]
    lookup(root, address, expected=directory)
    if yen == "flake" or (yen is None and (directory / "flake.nix").is_file()):
        run("nix", "flake", "check", "--no-write-lock-file", "path:.", cwd=directory)
    elif yen is not None or (directory / "default.nix").is_file():
        yen = yen or "default.nix"
        entry = (directory / yen).resolve()
        if not entry.is_relative_to(directory) or not entry.is_file():
            raise ValueError("Yen entry point must be a file inside the JD directory")
        run("nix", "eval", "--impure", "--file", str(entry), cwd=directory)
    print(f"{address}: {directory}")


def view(root, address, remote, destination, branch):
    path = lookup(root, address)
    destination = destination.resolve()
    if destination.is_relative_to(root) or exists(destination):
        raise ValueError("Choose a new destination outside the monorepo")
    if remote.startswith("-"):
        raise ValueError("Expected a Git repository URL or path")
    if branch.startswith("-"):
        raise ValueError("Expected a Git branch or ref")
    run(
        "josh", "clone", "--branch", branch, remote,
        f":/{path.relative_to(root).as_posix()}", str(destination), cwd=root,
    )
    run("jj", "git", "init", "--colocate", cwd=destination)


def main():
    parser = argparse.ArgumentParser(description="Compose flake templates and manage JD project directories")
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("init")
    compose_args = commands.add_parser("compose")
    compose_args.add_argument("target", type=Path)
    compose_args.add_argument("templates", nargs="+")
    new_args = commands.add_parser("new")
    new_args.add_argument("category")
    new_args.add_argument("title")
    new_args.add_argument("templates", nargs="+")
    provision_args = commands.add_parser("provision")
    provision_args.add_argument("id")
    provision_args.add_argument("templates", nargs="+")
    check_args = commands.add_parser("check")
    check_args.add_argument("directory", type=Path, nargs="?", default=Path("."))
    check_args.add_argument("yen", nargs="?")
    view_args = commands.add_parser("view")
    view_args.add_argument("id")
    view_args.add_argument("remote")
    view_args.add_argument("destination", type=Path)
    view_args.add_argument("branch", nargs="?", default="HEAD")
    args = parser.parse_args()

    if args.command == "compose":
        compose(args.target, args.templates)
    elif args.command == "init":
        init(Path.cwd())
    elif args.command == "check":
        directory = args.directory.absolute()
        check(jd_root(directory), directory, args.yen)
    else:
        root = jd_root(Path.cwd())
        if args.command == "new":
            provision(root, args.templates, category=args.category, title=args.title)
        elif args.command == "provision":
            provision(root, args.templates, address=args.id)
        elif args.command == "view":
            view(root, args.id, args.remote, args.destination, args.branch)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        raise SystemExit(f"jjoshd: {error}") from error

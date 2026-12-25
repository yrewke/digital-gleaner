"""Packs the reader's Python code. Needs only the standard library.

    pack_reader.py windows <python-dir> <wheel>...   finish an unpacked "embeddable" Python:
                                                     wheels and our code into <python-dir>/lib
    pack_reader.py release <out-dir>                 gleaner-reader.zip and SHA2-256SUMS for an update

Run from anywhere. The code comes from ../python and ../third_party/tiktok-scraper.
"""
import compileall
import hashlib
import pathlib
import py_compile
import sys
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCES = [ROOT / "python", ROOT / "third_party" / "tiktok-scraper"]


def reader_files():
    """(path on disk, name in the package) for every file that ships."""
    for source in SOURCES:
        for path in sorted(source.rglob("*")):
            name = path.relative_to(source)
            if path.is_file() and name.parts[0] != "tests" and (path.suffix == ".py" or path.name == "LICENSE"):
                yield path, name.as_posix()


def windows(python_dir, wheels):
    home = pathlib.Path(python_dir)
    lib = home / "lib"
    lib.mkdir()
    for wheel in wheels:
        with zipfile.ZipFile(wheel) as z:
            z.extractall(lib)
    for path, name in reader_files():
        target = lib / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(path.read_bytes())
    # Start time, measured (D-040): compiled files, and a standard library
    # that needs no decompression.
    if not compileall.compile_dir(lib, quiet=1, invalidation_mode=py_compile.PycInvalidationMode.UNCHECKED_HASH):
        raise SystemExit("compile failed")
    stdlib = next(home.glob("python3*.zip"))
    with zipfile.ZipFile(stdlib) as z:
        files = [(i.filename, z.read(i)) for i in z.infolist()]
    with zipfile.ZipFile(stdlib, "w", zipfile.ZIP_STORED) as z:
        for name, data in files:
            z.writestr(name, data)
    # The complete module path: nothing from the user's own Python gets in.
    next(home.glob("python3*._pth")).write_text(f"{stdlib.name}\n.\nlib\n", encoding="utf-8")


def release(out_dir):
    out = pathlib.Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    target = out / "gleaner-reader.zip"
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as z:
        for path, name in reader_files():
            info = zipfile.ZipInfo(name)      # fixed date: the same code gives the same file
            info.compress_type = zipfile.ZIP_DEFLATED
            z.writestr(info, path.read_bytes().replace(b"\r\n", b"\n"))
    digest = hashlib.sha256(target.read_bytes()).hexdigest()
    (out / "SHA2-256SUMS").write_text(f"{digest}  {target.name}\n", encoding="utf-8", newline="\n")
    print(digest, target.name)


if __name__ == "__main__":
    command, *rest = sys.argv[1:]
    if command == "windows":
        windows(rest[0], rest[1:])
    elif command == "release":
        release(*rest)
    else:
        raise SystemExit(__doc__)

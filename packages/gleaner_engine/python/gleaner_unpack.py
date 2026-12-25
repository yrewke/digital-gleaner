"""Unpacks a verified update: `gleaner_unpack <zip> <dir>`.

zipfile also reads yt-dlp's release file, which has a script line before the
zip data. Unpacked code starts faster: Python can keep its compiled files.
"""
import os
import sys
import zipfile


def main(args):
    source, target = args
    root = os.path.realpath(target)
    with zipfile.ZipFile(source) as z:
        for name in z.namelist():
            path = os.path.realpath(os.path.join(root, name))
            if path != root and not path.startswith(root + os.sep):
                raise ValueError(f"unsafe path in the archive: {name}")
        z.extractall(root)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

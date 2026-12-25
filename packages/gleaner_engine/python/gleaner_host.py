"""Android only: runs one Python module the way a command line would.

PythonService.kt calls run() with the write ends of two pipes. Importing
happens once per process; a second run in the same process starts warm.
"""
import importlib
import os
import sys
import traceback


def run(module, args, libs, out_fd, err_fd):
    """Run module.main(args) with stdout and stderr on the pipes. Returns the exit code."""
    old = sys.stdout, sys.stderr
    with os.fdopen(out_fd, "w", encoding="utf-8", errors="replace", buffering=1) as out, \
            os.fdopen(err_fd, "w", encoding="utf-8", errors="replace", buffering=1) as err:
        sys.stdout, sys.stderr = out, err
        try:
            # Downloaded versions come before the ones inside the app.
            for lib in reversed([str(lib) for lib in libs]):
                if lib not in sys.path:
                    sys.path.insert(0, lib)
            return _code(importlib.import_module(str(module)).main([str(a) for a in args]), err)
        except SystemExit as e:
            return _code(e.code, err)
        except BaseException:
            traceback.print_exc()
            return 1
        finally:
            sys.stdout, sys.stderr = old


def _code(value, err):
    """An exit value as sys.exit() reads it: None is 0, text is printed and means 1."""
    if value is None or isinstance(value, int):
        return int(value or 0)
    err.write(f"{value}\n")
    return 1

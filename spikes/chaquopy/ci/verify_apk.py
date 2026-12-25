"""List every native library in the APK, including those inside Chaquopy's
nested archives, and fail if one is not a 64-bit ARM ELF file or if a
required library is missing. Usage: python verify_apk.py app.apk"""
import io
import struct
import sys
import zipfile

found, bad, dists = [], [], set()


def walk(archive, prefix):
    for item in archive.infolist():
        data = archive.read(item)
        name = prefix + item.filename
        if data[:4] == b"\x7fELF":
            machine = struct.unpack_from("<H", data, 18)[0]
            good = data[4] == 2 and machine == 183    # ELFCLASS64, EM_AARCH64
            found.append(name)
            print(f"{'arm64' if good else 'BAD  '} {item.file_size:>10} {name}")
            if not good:
                bad.append(name)
        elif data[:4] == b"PK\x03\x04":
            walk(zipfile.ZipFile(io.BytesIO(data)), name + "!")
        if ".dist-info/" in item.filename:
            dists.add(item.filename.split(".dist-info/")[0].split("/")[-1])


walk(zipfile.ZipFile(sys.argv[1]), "")
print("packages:", ", ".join(sorted(dists)))
missing = [part for part in ("_cffi_backend", "curl_cffi/_wrapper", "libc++_shared-", "libpython3.")
           if not any(part in name for name in found)]
if bad or missing:
    sys.exit(f"not arm64: {bad}; missing: {missing}")

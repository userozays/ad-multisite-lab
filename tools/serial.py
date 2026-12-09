#!/usr/bin/env python3
"""Drive a VM's TCP serial console from the host (used to install RTR01 headlessly).

Sends a line (or several, separated by a literal \\n) and reads output until a regex
matches or the timeout expires. ANSI escape codes are stripped from the output.

    tools/serial.py "root" "# " 10
    tools/serial.py "ERASE_DISKS=/dev/vda setup-alpine -e -f /tmp/answers; echo RC=$?" "RC=\\d" 300
    tools/serial.py "" "login: " 90          # only wait/read

Env: SERIAL_HOST (default 127.0.0.1), SERIAL_PORT (default 4555)
"""
import os
import re
import socket
import sys
import time


def main() -> None:
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    text, pattern, timeout = sys.argv[1], sys.argv[2], float(sys.argv[3])
    host = os.environ.get("SERIAL_HOST", "127.0.0.1")
    port = int(os.environ.get("SERIAL_PORT", "4555"))

    s = socket.create_connection((host, port), timeout=5)
    s.settimeout(0.5)

    # Drain anything buffered before we send
    end = time.time() + 1
    while time.time() < end:
        try:
            if not s.recv(65536):
                break
        except socket.timeout:
            break

    if text:
        for line in text.split("\\n"):
            s.sendall(line.encode() + b"\r")
            time.sleep(0.15)

    rx = re.compile(pattern.encode(), re.S) if pattern else None
    buf = b""
    end = time.time() + timeout
    matched = False
    while time.time() < end:
        try:
            d = s.recv(65536)
            if d:
                buf += d
                if rx and rx.search(buf[-4000:]):
                    matched = True
                    break
        except socket.timeout:
            pass

    out = re.sub(rb"\x1b\[[0-9;?]*[A-Za-z]", b"", buf).decode("utf-8", "replace")
    out = "".join(ch for ch in out if ch in "\n\t" or ch >= " ")
    print(out[-3000:])
    print("\n[MATCHED]" if matched else "\n[TIMEOUT]")
    sys.exit(0 if matched or not rx else 1)


if __name__ == "__main__":
    main()

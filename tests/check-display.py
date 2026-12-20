"""Check QEMU's actual display without moving the pointer or installing guest tools."""
import json
import socket
import sys
import time

from PIL import Image


def wallpaper(image):
    # build.sh creates a vertical #0f2027 to #2c5364 gradient. Sample
    # across both halves, avoiding the centered text and top panel.
    levels = []
    for y in (0.2, 0.8):
        samples = []
        for x in range(1, 10):
            r, g, b = image.getpixel((image.width * x // 10, int(image.height * y)))
            if 8 <= r <= 55 and r + 8 < g and g + 2 < b <= 115:
                samples.append(b)
        if len(samples) < 7:
            return False
        levels.append(sorted(samples)[len(samples) // 2])
    return levels[1] > levels[0] + 10


def command(stream, name, **args):
    stream.write(json.dumps(dict(execute=name, arguments=args)).encode() + b"\n")
    while True:
        reply = json.loads(stream.readline())
        if "error" in reply:
            raise RuntimeError(reply["error"])
        if "return" in reply:
            return


def check(path, frame, output):
    with socket.socket(socket.AF_UNIX) as sock:
        sock.settimeout(20)
        sock.connect(path)
        with sock.makefile("rwb", buffering=0) as stream:
            if "QMP" not in json.loads(stream.readline()):
                raise RuntimeError("Missing QEMU monitor greeting")
            command(stream, "qmp_capabilities")
            deadline = time.monotonic() + 120
            while True:
                command(stream, "screendump", filename=frame)
                with Image.open(frame) as image:
                    image.save(output)
                    if wallpaper(image.convert("RGB")):
                        return
                if time.monotonic() >= deadline:
                    raise SystemExit("Wallpaper missing from QEMU display after 120 seconds")
                time.sleep(5)


if __name__ == "__main__":
    check(*sys.argv[1:])

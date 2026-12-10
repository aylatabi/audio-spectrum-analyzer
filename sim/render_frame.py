"""Turn tb_vga_frame's vga_frame.txt (640x480 lines of 'RGB' 4-bit hex) into a PNG.

    python sim/render_frame.py vga_frame.txt vga_frame.png
"""
import sys

from PIL import Image


def main(src: str, dst: str) -> None:
    lines = open(src, encoding="ascii").read().split()
    assert len(lines) == 640 * 480, f"expected 307200 pixels, got {len(lines)}"
    img = Image.new("RGB", (640, 480))
    img.putdata([tuple(int(c, 16) * 17 for c in px) for px in lines])
    img.save(dst)
    print(f"wrote {dst}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])

"""Generate WI-Cart launcher icon from AppTheme palette."""
from pathlib import Path

from PIL import Image, ImageDraw

MINT = (218, 241, 222, 255)  # #DAF1DE
INK = (35, 83, 71, 255)  # #235347
INK_DEEP = (22, 56, 50, 255)  # #163832

SIZE = 1024


def draw_cart(d: ImageDraw.ImageDraw, cutout) -> None:
    cx, cy = SIZE // 2, SIZE // 2 + 20
    handle_w = 48
    d.rounded_rectangle(
        [cx - 310, cy - 250, cx - 310 + handle_w, cy - 40], radius=24, fill=INK
    )
    d.rounded_rectangle(
        [cx - 310, cy - 250, cx - 40, cy - 250 + handle_w], radius=24, fill=INK
    )
    bx0, by0, bx1, by1 = cx - 220, cy - 160, cx + 260, cy + 120
    basket = [
        (bx0 + 40, by0),
        (bx1 - 20, by0),
        (bx1, by1),
        (bx0, by1),
    ]
    d.polygon(basket, fill=INK)
    pad_x, pad_y = 70, 55
    cell_w = (bx1 - bx0 - pad_x * 2 - 30) // 2
    cell_h = (by1 - by0 - pad_y * 2 - 30) // 2
    for row in range(2):
        for col in range(2):
            x0 = bx0 + pad_x + col * (cell_w + 30) + 10
            y0 = by0 + pad_y + row * (cell_h + 30)
            d.rounded_rectangle(
                [x0, y0, x0 + cell_w, y0 + cell_h], radius=18, fill=cutout
            )
    d.rounded_rectangle(
        [bx0 - 10, by1 - 10, bx1 + 30, by1 + 45], radius=22, fill=INK_DEEP
    )
    r = 70
    for wx in (bx0 + 90, bx1 - 70):
        d.ellipse([wx - r, by1 + 40, wx + r, by1 + 40 + 2 * r], fill=INK)
        d.ellipse(
            [
                wx - r // 2,
                by1 + 40 + r // 2,
                wx + r // 2,
                by1 + 40 + 3 * r // 2,
            ],
            fill=cutout if cutout[3] == 255 else MINT,
        )


def main() -> None:
    out_dir = Path("apps/mobile/assets/icon")
    out_dir.mkdir(parents=True, exist_ok=True)

    img = Image.new("RGBA", (SIZE, SIZE), MINT)
    draw_cart(ImageDraw.Draw(img), MINT)
    path = out_dir / "app_icon.png"
    img.save(path, "PNG")
    print("wrote", path)

    fg = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw_cart(ImageDraw.Draw(fg), MINT)
    fg_path = out_dir / "app_icon_foreground.png"
    fg.save(fg_path, "PNG")
    print("wrote", fg_path)


if __name__ == "__main__":
    main()

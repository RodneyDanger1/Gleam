import collections
import glob
import math
import os
from PIL import Image, ImageEnhance, ImageFilter

ARTIFACT_DIR = (
    "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/"
    "49be3965-1b14-45da-a494-710373a11973"
)
OUT_ICONS = "/home/antigravity/prism_cascade/assets/ui/icons"
OUT_BOARD = "/home/antigravity/prism_cascade/assets/ui/board"
OUT_KENNEY = "/home/antigravity/prism_cascade/assets/ui/kenney"
OUT_STORE = "/home/antigravity/prism_cascade/assets/store"
ANDROID_RES = "/home/antigravity/prism_cascade/android/app/src/main/res"


def extract_quadrant_rgba(
    img: Image.Image,
    row: int,
    col: int,
    target_size: int,
    pad_frac: float = 0.04,
    bg_tol_low: float = 24.0,
    bg_tol_high: float = 48.0,
) -> Image.Image:
    w, h = img.size
    hw, hh = w // 2, h // 2
    crop = img.crop((col * hw, row * hh, (col + 1) * hw, (row + 1) * hh)).convert("RGBA")
    cw, ch = crop.size
    px = crop.load()

    samples = []
    for x in range(cw):
        for y in (0, 1, ch - 2, ch - 1):
            r, g, b, _ = px[x, y]
            samples.append((r, g, b))
    for y in range(ch):
        for x in (0, 1, cw - 2, cw - 1):
            r, g, b, _ = px[x, y]
            samples.append((r, g, b))
    bg_r = sum(s[0] for s in samples) / len(samples)
    bg_g = sum(s[1] for s in samples) / len(samples)
    bg_b = sum(s[2] for s in samples) / len(samples)

    def dist(r: int, g: int, b: int) -> float:
        return math.sqrt((r - bg_r) ** 2 + (g - bg_g) ** 2 + (b - bg_b) ** 2)

    visited = bytearray(cw * ch)
    alpha_map = [255] * (cw * ch)
    q = collections.deque()

    for x in range(cw):
        for y in (0, ch - 1):
            idx = y * cw + x
            if not visited[idx]:
                r, g, b, _ = px[x, y]
                if dist(r, g, b) <= bg_tol_high:
                    visited[idx] = 1
                    q.append((x, y))
    for y in range(ch):
        for x in (0, cw - 1):
            idx = y * cw + x
            if not visited[idx]:
                r, g, b, _ = px[x, y]
                if dist(r, g, b) <= bg_tol_high:
                    visited[idx] = 1
                    q.append((x, y))

    while q:
        x, y = q.popleft()
        idx = y * cw + x
        r, g, b, _ = px[x, y]
        d = dist(r, g, b)
        if d <= bg_tol_low:
            alpha_map[idx] = 0
        else:
            t = (d - bg_tol_low) / (bg_tol_high - bg_tol_low)
            alpha_map[idx] = max(0, min(255, int(t * 255)))

        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < cw and 0 <= ny < ch:
                nidx = ny * cw + nx
                if not visited[nidx]:
                    nr, ng, nb, _ = px[nx, ny]
                    nd = dist(nr, ng, nb)
                    if nd <= bg_tol_high:
                        visited[nidx] = 1
                        q.append((nx, ny))

    min_x, min_y, max_x, max_y = cw, ch, -1, -1
    for y in range(ch):
        row_off = y * cw
        for x in range(cw):
            a = alpha_map[row_off + x]
            r, g, b, _ = px[x, y]
            if a == 0:
                px[x, y] = (0, 0, 0, 0)
            else:
                if a < 255:
                    inv = a / 255.0
                    if inv > 0.08:
                        r = min(255, int(max(0, (r - bg_r * (1 - inv)) / inv)))
                        g = min(255, int(max(0, (g - bg_g * (1 - inv)) / inv)))
                        b = min(255, int(max(0, (b - bg_b * (1 - inv)) / inv)))
                px[x, y] = (r, g, b, a)
                if a > 12:
                    if x < min_x:
                        min_x = x
                    if y < min_y:
                        min_y = y
                    if x > max_x:
                        max_x = x
                    if y > max_y:
                        max_y = y

    if max_x <= min_x or max_y <= min_y:
        return crop.resize((target_size, target_size), Image.Resampling.LANCZOS)

    tight = crop.crop((min_x, min_y, max_x + 1, max_y + 1))
    inner = int(target_size * (1.0 - 2.0 * pad_frac))
    tw, th = tight.size
    scale = min(inner / tw, inner / th)
    nw = max(1, int(round(tw * scale)))
    nh = max(1, int(round(th * scale)))
    resized = tight.resize((nw, nh), Image.Resampling.LANCZOS)

    out = Image.new("RGBA", (target_size, target_size), (0, 0, 0, 0))
    out.paste(resized, ((target_size - nw) // 2, (target_size - nh) // 2), resized)
    return out


def tint_white_sprite(src_path: str, dest_path: str, color: tuple[int, int, int]) -> None:
    im = Image.open(src_path).convert("RGBA")
    px = im.load()
    w, h = im.size
    tr, tg, tb = color
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                px[x, y] = (0, 0, 0, 0)
            else:
                lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
                px[x, y] = (
                    min(255, int(tr * lum)),
                    min(255, int(tg * lum)),
                    min(255, int(tb * lum)),
                    a,
                )
    im.save(dest_path, optimize=True)


def extract_app_icon_foreground(master: Image.Image) -> Image.Image:
    # Master is 1024x1024 with deep cosmic blue bg and centered gold/jewel crest in middle ~66%
    im = master.convert("RGBA").resize((432, 432), Image.Resampling.LANCZOS)
    px = im.load()
    cw, ch = im.size
    visited = bytearray(cw * ch)
    q = collections.deque()

    # Background is dark royal blue (R < 55, G < 65, B between 35..135) outside radius ~125
    def is_bg(x: int, y: int) -> bool:
        dx = x - cw * 0.5
        dy = y - ch * 0.5
        rad = math.sqrt(dx * dx + dy * dy)
        if rad < 118:
            return False
        if rad > 162:
            return True
        r, g, b, _ = px[x, y]
        # Gold has high R/G; ruby/amber/emerald jewels have bright saturation
        return b >= r - 6 and r < 82 and g < 92 and b < 175

    for x in range(cw):
        for y in (0, ch - 1):
            idx = y * cw + x
            if not visited[idx] and is_bg(x, y):
                visited[idx] = 1
                q.append((x, y))
    for y in range(ch):
        for x in (0, cw - 1):
            idx = y * cw + x
            if not visited[idx] and is_bg(x, y):
                visited[idx] = 1
                q.append((x, y))

    mask = Image.new("L", (cw, ch), 255)
    mpx = mask.load()
    while q:
        x, y = q.popleft()
        mpx[x, y] = 0
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < cw and 0 <= ny < ch:
                nidx = ny * cw + nx
                if not visited[nidx] and is_bg(nx, ny):
                    visited[nidx] = 1
                    q.append((nx, ny))

    # Clear stray isolated corner star pixels outside the crest radius
    for y in range(ch):
        for x in range(cw):
            dx = x - cw * 0.5
            dy = y - ch * 0.5
            if dx * dx + dy * dy > 160 * 160:
                mpx[x, y] = 0

    mask = mask.filter(ImageFilter.GaussianBlur(radius=1.0))
    im.putalpha(mask)
    return im


def build_launcher_assets() -> None:
    master = Image.open(f"{ARTIFACT_DIR}/gleam_app_icon_master_1798406482245.jpg").convert("RGBA")
    os.makedirs(OUT_STORE, exist_ok=True)

    # 1. Play Store 512x512 crisp full icon (rounded corner optional by store, keep full square high-res)
    store_512 = master.convert("RGB").resize((512, 512), Image.Resampling.LANCZOS)
    store_512.save(f"{OUT_STORE}/gleam_play_icon_512.png", optimize=True)

    # 2. Android Adaptive 432x432 Background + Foreground drawables
    bg_dir = os.path.join(ANDROID_RES, "drawable-xxxhdpi")
    os.makedirs(bg_dir, exist_ok=True)
    # Create clean starry gradient background directly from outer radial colors of master
    bg = master.crop((0, 0, 1024, 1024)).resize((432, 432), Image.Resampling.LANCZOS)
    # Soften central area of bg layer so foreground icon pops cleanly if parallax shifts
    bg = ImageEnhance.Brightness(bg.filter(ImageFilter.GaussianBlur(radius=8))).enhance(0.88)
    bg.convert("RGB").save(os.path.join(bg_dir, "ic_launcher_bg_art.png"), optimize=True)

    fg = extract_app_icon_foreground(master)
    fg.save(os.path.join(bg_dir, "ic_launcher_fg_art.png"), optimize=True)

    # 3. Pre-composited mipmap launcher PNGs for all Android screen densities
    densities = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    for folder, px_size in densities.items():
        dest = os.path.join(ANDROID_RES, folder, "ic_launcher.png")
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        # Zoom slightly by 6% for crisp iconic impact on legacy launchers
        crop_pad = int(1024 * 0.04)
        zoomed = master.crop((crop_pad, crop_pad, 1024 - crop_pad, 1024 - crop_pad))
        zoomed.resize((px_size, px_size), Image.Resampling.LANCZOS).convert("RGBA").save(dest, optimize=True)
        print(f"Saved {dest} ({px_size}x{px_size})")


def main() -> None:
    os.makedirs(OUT_ICONS, exist_ok=True)
    os.makedirs(OUT_BOARD, exist_ok=True)

    icons_a = Image.open(f"{ARTIFACT_DIR}/ui_icons_set_a_1798406484933.jpg")
    icons_b = Image.open(f"{ARTIFACT_DIR}/ui_icons_set_b_1798406487331.jpg")
    props_sheet = Image.open(f"{ARTIFACT_DIR}/ui_board_props_sheet_1798406487426.jpg")
    tiles_sheet = Image.open(f"{ARTIFACT_DIR}/ui_board_tiles_sheet_1798406504150.jpg")

    icon_jobs = [
        (icons_a, 0, 0, f"{OUT_ICONS}/icon_crown.png"),
        (icons_a, 0, 1, f"{OUT_ICONS}/icon_quests.png"),
        (icons_a, 1, 0, f"{OUT_ICONS}/icon_shop.png"),
        (icons_a, 1, 1, f"{OUT_ICONS}/icon_help.png"),
        (icons_b, 0, 0, f"{OUT_ICONS}/icon_shard.png"),
        (icons_b, 0, 1, f"{OUT_ICONS}/icon_coin.png"),
        (icons_b, 1, 0, f"{OUT_ICONS}/icon_piggy.png"),
        (icons_b, 1, 1, f"{OUT_ICONS}/icon_hammer.png"),
        (props_sheet, 0, 1, f"{OUT_ICONS}/icon_compass.png"),
        (props_sheet, 1, 0, f"{OUT_ICONS}/icon_album.png"),
        (props_sheet, 1, 1, f"{OUT_ICONS}/icon_friends.png"),
        (props_sheet, 0, 0, f"{OUT_BOARD}/pawn_explorer.png"),
        (tiles_sheet, 0, 0, f"{OUT_BOARD}/tile_sanctum.png"),
        (tiles_sheet, 0, 1, f"{OUT_BOARD}/tile_coin.png"),
        (tiles_sheet, 1, 0, f"{OUT_BOARD}/tile_dice.png"),
        (tiles_sheet, 1, 1, f"{OUT_BOARD}/tile_cursed.png"),
    ]
    for sheet, r, c, dest in icon_jobs:
        out = extract_quadrant_rgba(sheet, r, c, target_size=256, pad_frac=0.04)
        out.save(dest, optimize=True)
        print(f"Extracted {os.path.basename(dest)} (corner_a={out.getpixel((0, 0))[3]}, center_a={out.getpixel((128, 128))[3]})")

    # Color-grade Kenney Fantasy Borders & Adventure Banners to Gleam Burnished Gold / Royal Indigo
    tint_white_sprite(f"{OUT_KENNEY}/borders/panel-005.png", f"{OUT_KENNEY}/borders/gold_panel_005.png", (255, 214, 110))
    tint_white_sprite(f"{OUT_KENNEY}/borders/panel-015.png", f"{OUT_KENNEY}/borders/gold_panel_015.png", (255, 214, 110))
    tint_white_sprite(f"{OUT_KENNEY}/borders/divider-003.png", f"{OUT_KENNEY}/borders/gold_divider_003.png", (255, 214, 110))
    tint_white_sprite(f"{OUT_KENNEY}/borders/divider-004.png", f"{OUT_KENNEY}/borders/gold_divider_004.png", (120, 224, 255))

    # Measure & print exact alpha bounding boxes of Kenney 9-slice sprites
    for p in sorted(glob.glob(f"{OUT_KENNEY}/buttons/*_rectangle_depth_gloss.png")[:2] + [f"{OUT_KENNEY}/borders/gold_panel_005.png", f"{OUT_KENNEY}/adventure/banner_classic_curtain.png"]):
        im = Image.open(p).convert("RGBA")
        print(f"9-Slice Sprite {os.path.basename(p)}: size={im.size}, bbox={im.getbbox()}")

    build_launcher_assets()


if __name__ == "__main__":
    main()

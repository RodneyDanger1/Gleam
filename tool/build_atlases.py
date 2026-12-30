import collections
import math
import os
from PIL import Image

ARTIFACT_DIR = (
    "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/"
    "49be3965-1b14-45da-a494-710373a11973"
)
OUT_SPRITES = "/home/antigravity/prism_cascade/assets/sprites"
OUT_BACKDROPS = "/home/antigravity/prism_cascade/assets/backdrops"


def extract_quadrant_rgba(
    img: Image.Image,
    row: int,
    col: int,
    target_size: int,
    pad_frac: float = 0.06,
    bg_tol_low: float = 28.0,
    bg_tol_high: float = 56.0,
) -> Image.Image:
    w, h = img.size
    hw, hh = w // 2, h // 2
    crop = img.crop((col * hw, row * hh, (col + 1) * hw, (row + 1) * hh)).convert("RGBA")
    cw, ch = crop.size
    px = crop.load()

    # Sample background RGB median/average from outer 4px border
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

    # BFS flood-fill from image border through pixels close to bg color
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

    # Apply extracted alpha and find tight bounding box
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
                    # Slight bright lift on semi-transparent border pixels to eliminate dark rim fringe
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


def main() -> None:
    os.makedirs(OUT_SPRITES, exist_ok=True)
    os.makedirs(OUT_BACKDROPS, exist_ok=True)

    gems_a = Image.open(f"{ARTIFACT_DIR}/gems_3d_set_a_1798321483062.jpg")
    gems_b = Image.open(f"{ARTIFACT_DIR}/gems_3d_set_b_1798321482906.jpg")
    landmarks = Image.open(f"{ARTIFACT_DIR}/ruins_landmarks_set_1798321485164.jpg")
    props = Image.open(f"{ARTIFACT_DIR}/props_dice_chests_1798321511417.jpg")

    quads_256 = [
        (gems_a, 0, 0, "gem_ruby.png"),
        (gems_a, 0, 1, "gem_topaz.png"),
        (gems_a, 1, 0, "gem_citrine.png"),
        (gems_a, 1, 1, "gem_emerald.png"),
        (gems_b, 0, 0, "gem_sapphire.png"),
        (gems_b, 0, 1, "gem_amethyst.png"),
        (gems_b, 1, 0, "gem_diamond.png"),
        (gems_b, 1, 1, "gem_prismatic_orb.png"),
        (props, 0, 0, "prop_dice.png"),
        (props, 0, 1, "prop_chest.png"),
        (props, 1, 0, "prop_shield.png"),
        (props, 1, 1, "prop_pack.png"),
    ]
    for sheet, r, c, fname in quads_256:
        out = extract_quadrant_rgba(sheet, r, c, target_size=256, pad_frac=0.05)
        out.save(f"{OUT_SPRITES}/{fname}", optimize=True)
        print(f"Saved {fname}")

    quads_384 = [
        (landmarks, 0, 0, "landmark_agora.png"),
        (landmarks, 0, 1, "landmark_observatory.png"),
        (landmarks, 1, 0, "landmark_ziggurat.png"),
        (landmarks, 1, 1, "landmark_citadel.png"),
    ]
    for sheet, r, c, fname in quads_384:
        out = extract_quadrant_rgba(sheet, r, c, target_size=384, pad_frac=0.04)
        out.save(f"{OUT_SPRITES}/{fname}", optimize=True)
        print(f"Saved {fname}")

    # Optimized atmospheric backdrops
    twilight = Image.open(f"{ARTIFACT_DIR}/ruins_board_backdrop_1798321490836.jpg").convert("RGB")
    twilight = twilight.resize((720, 1280), Image.Resampling.LANCZOS)
    twilight.save(f"{OUT_BACKDROPS}/ruins_twilight.jpg", quality=86, optimize=True)

    island = Image.open(f"{ARTIFACT_DIR}/ruins_board_env_1798321507000.jpg").convert("RGB")
    island = island.resize((768, 768), Image.Resampling.LANCZOS)
    island.save(f"{OUT_BACKDROPS}/ruins_board_island.jpg", quality=86, optimize=True)
    print("Saved backdrops OK")


if __name__ == "__main__":
    main()

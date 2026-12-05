import sys
from pathlib import Path

from fontTools.ttLib import TTFont


def check_fonts(directory):
    expected_styles = {
        "Regular": 400,
        "Medium": 500,
        "Bold": 700,
        "Italic": 400,
        "Medium Italic": 500,
        "Bold Italic": 700,
    }
    fonts = list(directory.glob("*.ttf"))
    assert len(fonts) == len(expected_styles), f"Expected six faces, found {len(fonts)}"
    found_styles = set()
    for path in fonts:
        with TTFont(path) as font:
            names = font["name"]
            family = names.getDebugName(16) or names.getDebugName(1)
            style = names.getDebugName(17) or names.getDebugName(2)
            assert family == "OpenMono Nerd Font Mono", (path, family)
            assert style in expected_styles, (path, style)
            assert font["OS/2"].usWeightClass == expected_styles[style], (path, style)
            assert bool(font["OS/2"].fsSelection & 1) == ("Italic" in style), path
            cmap = font.getBestCmap()
            metrics = font["hmtx"].metrics
            cell = metrics[cmap[ord("M")]][0]
            assert cell == 600, (path, cell)
            # Catch the original Rex overlap: em dash and arrows were two cells wide.
            for char in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789—…→✓⚠\ue0b0\uf121":
                assert ord(char) in cmap, (path, char)
                assert metrics[cmap[ord(char)]][0] == cell, (path, char)
            assert all(metrics[glyph][0] == cell for glyph in cmap.values()), path
            assert len(cmap) > 13000, (path, len(cmap))
            features = {record.FeatureTag for record in font["GSUB"].table.FeatureList.FeatureRecord}
            assert {"calt", "cv01", "cv02", "cv03", "cv04"} <= features, path
            found_styles.add(style)
            print(f"PASS {path.name}: weight {expected_styles[style]}, single-cell glyphs and Nerd icons")
    assert found_styles == set(expected_styles), found_styles


if __name__ == "__main__":
    check_fonts(Path(sys.argv[1]))

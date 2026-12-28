"""Contrato del material norte de Plasma: vidrio independiente del dock."""
import unittest
from pathlib import Path
from xml.etree import ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
PIECES = ("topleft", "top", "topright", "left", "center", "right",
          "bottomleft", "bottom", "bottomright")


class TopbarGlassTest(unittest.TestCase):
    def test_north_frame_uses_translucency_and_opaque_blur_masks(self):
        for style in ("DylanOS-Crimson", "DylanOS-Crimson-Glass"):
            for rel, opacity, dock_opacity in (
                ("widgets/panel-background.svg", 0.36, 0.42),
                ("translucent/widgets/panel-background.svg", 0.29, 0.34),
            ):
                with self.subTest(style=style, file=rel):
                    root = ET.parse(ROOT / "themes/plasma" / style / rel).getroot()
                    ids = {element.get("id"): element for element in root.iter() if element.get("id")}
                    for piece in PIECES:
                        base = next(e for e in ids["north-" + piece].iter()
                                    if e.get("data-dylanos") == "relleno-superior")
                        self.assertAlmostEqual(float(base.get("fill-opacity")), opacity)
                        # KSvg busca la máscara como «mask-» + prefijo.
                        mask = ids["mask-north-" + piece]
                        self.assertEqual(mask.get("fill-opacity", "1"), "1")
                    # El material del dock inferior no se retoca.
                    self.assertAlmostEqual(float(next(e for e in ids["south-center"].iter()
                                                     if e.get("data-dylanos") == "relleno").get("fill-opacity")),
                                           dock_opacity)
                    self.assertIn("north-crimson-glass-tint", ids)
                    self.assertIn("north-hint-top-margin", ids)

    def test_base_frame_does_not_force_a_thicker_top_bar(self):
        # Plasma carga cada panel con el prefijo base y fija el grosor mínimo
        # con top+bottom de ese marco; si supera la barra de 26 px, la guarda
        # más gruesa en cada inicio de sesión.
        import re
        layout = (ROOT / "themes/lookandfeel/org.dylanos.crimson/contents/layouts/org.kde.plasma.desktop-layout.js").read_text()
        # La barra se escala con la pantalla y nunca baja de este mínimo.
        alto = int(re.search(r"var altoBarra = Math\.max\((\d+),", layout).group(1))
        for style in ("DylanOS-Crimson", "DylanOS-Crimson-Glass"):
            for rel in ("widgets/panel-background.svg", "translucent/widgets/panel-background.svg"):
                with self.subTest(style=style, file=rel):
                    root = ET.parse(ROOT / "themes/plasma" / style / rel).getroot()
                    ids = {element.get("id"): element for element in root.iter() if element.get("id")}

                    def alto_pieza(nombre):
                        caja = next(e for e in ids[nombre].iter() if e.tag.endswith("rect"))
                        return float(caja.get("height"))

                    self.assertLessEqual(alto_pieza("top") + alto_pieza("bottom"), alto)

    def test_top_panel_is_explicitly_translucent(self):
        layout = (ROOT / "themes/lookandfeel/org.dylanos.crimson/contents/layouts/org.kde.plasma.desktop-layout.js").read_text()
        self.assertIn('superior.opacity = "translucent"', layout)
        self.assertIn('superior.location = "top"', layout)

#!/usr/bin/env python3
"""
Fetches Android 16 (AOSP / LineageOS 23.0) SystemUI AnimatedVectorDrawable XMLs
and UnifiedBattery vector glyphs from upstream and compiles them into static,
zero-dependency Dart files for Marial.

Usage:
  python3 tool/import_aosp_icons.py
  python3 tool/import_aosp_icons.py --base-url https://raw.githubusercontent.com/LineageOS/android_frameworks_base/lineage-23.0
"""

from __future__ import annotations

import argparse
import base64
import re
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

DEFAULT_BASE_URL = (
    "https://android.googlesource.com/platform/frameworks/base/+/refs/heads/android16-qpr2-release"
)
NS = "{http://schemas.android.com/apk/res/android}"
AAPT = "{http://schemas.android.com/aapt}"

ICON_REFRESH_DIR = (
    "packages/SystemUI/res/flag(com.android.systemui.icon_refresh_2025)/drawable"
)
BASE_DRAWABLE_DIR = "packages/SystemUI/res/drawable"
ANIM_DIR = "packages/SystemUI/res/anim"
SETTINGSLIB_DRAWABLE_DIR = "packages/SettingsLib/res/drawable"
CORE_DRAWABLE_DIR = "core/res/res/drawable"
CORE_ANIM_DIR = "core/res/res/anim"
PATHS_XML = "packages/SystemUI/res/values/paths.xml"
BATTERY_FRAME_KT = (
    "packages/SystemUI/src/com/android/systemui/statusbar/pipeline/battery/shared/ui/BatteryFrame.kt"
)
BATTERY_GLYPH_KT = (
    "packages/SystemUI/src/com/android/systemui/statusbar/pipeline/battery/shared/ui/BatteryGlyph.kt"
)

AVD_TARGETS: list[tuple[str, str]] = [
    ("autoRotateOn", f"{ICON_REFRESH_DIR}/qs_auto_rotate_icon_on.xml"),
    ("autoRotateOff", f"{ICON_REFRESH_DIR}/qs_auto_rotate_icon_off.xml"),
    ("bluetoothOn", f"{ICON_REFRESH_DIR}/qs_bluetooth_icon_on.xml"),
    ("bluetoothOff", f"{ICON_REFRESH_DIR}/qs_bluetooth_icon_off.xml"),
    ("bluetoothDisconnected", f"{ICON_REFRESH_DIR}/qs_bluetooth_icon_disconnected.xml"),
    ("bluetoothSearch", f"{ICON_REFRESH_DIR}/qs_bluetooth_icon_search.xml"),
    ("darkThemeOn", f"{ICON_REFRESH_DIR}/qs_light_dark_theme_icon_on.xml"),
    ("darkThemeOff", f"{ICON_REFRESH_DIR}/qs_light_dark_theme_icon_off.xml"),
    ("nightLightOn", f"{ICON_REFRESH_DIR}/qs_nightlight_icon_on.xml"),
    ("nightLightOff", f"{ICON_REFRESH_DIR}/qs_nightlight_icon_off.xml"),
    ("flashlightOn", f"{ICON_REFRESH_DIR}/qs_flashlight_icon_on.xml"),
    ("flashlightOff", f"{ICON_REFRESH_DIR}/qs_flashlight_icon_off.xml"),
    ("batterySaverOn", f"{ICON_REFRESH_DIR}/qs_battery_saver_icon_on.xml"),
    ("batterySaverOff", f"{ICON_REFRESH_DIR}/qs_battery_saver_icon_off.xml"),
    ("dndOn", f"{BASE_DRAWABLE_DIR}/qs_dnd_icon_on.xml"),
    ("dndOff", f"{BASE_DRAWABLE_DIR}/qs_dnd_icon_off.xml"),
    ("rotateButtonCcw", f"{BASE_DRAWABLE_DIR}/ic_sysbar_rotate_button_ccw_start_0.xml"),
    ("rotateButtonCw", f"{BASE_DRAWABLE_DIR}/ic_sysbar_rotate_button_cw_start_0.xml"),
    ("speakerOn", f"{ICON_REFRESH_DIR}/ic_speaker_on.xml"),
    ("speakerMute", f"{ICON_REFRESH_DIR}/ic_speaker_mute.xml"),
    ("wifiOff", f"{ICON_REFRESH_DIR}/ic_signal_wifi_off.xml"),
    ("wifi0", f"{SETTINGSLIB_DRAWABLE_DIR}/ic_wifi_0.xml"),
    ("wifi1", f"{SETTINGSLIB_DRAWABLE_DIR}/ic_wifi_1.xml"),
    ("wifi2", f"{SETTINGSLIB_DRAWABLE_DIR}/ic_wifi_2.xml"),
    ("wifi3", f"{SETTINGSLIB_DRAWABLE_DIR}/ic_wifi_3.xml"),
]


class Fetcher:
    def __init__(self, base_url: str, proxy: str | None = None) -> None:
        self.base_url = base_url.rstrip("/")
        self.is_gitiles = "googlesource.com" in self.base_url
        self.cache: dict[str, str] = {}
        if proxy:
            handler = urllib.request.ProxyHandler({"http": proxy, "https": proxy})
            self.opener = urllib.request.build_opener(handler)
        else:
            self.opener = urllib.request.build_opener()

    def get(self, rel_path: str) -> str:
        if rel_path in self.cache:
            return self.cache[rel_path]
        encoded = urllib.parse.quote(rel_path, safe="/")
        url = f"{self.base_url}/{encoded}"
        if self.is_gitiles:
            url += "?format=TEXT"
        req = urllib.request.Request(
            url, headers={"User-Agent": "marial-aosp-importer/1.0"}
        )
        with self.opener.open(req, timeout=20) as resp:
            raw = resp.read()
        if self.is_gitiles:
            text = base64.b64decode(raw).decode("utf-8")
        else:
            text = raw.decode("utf-8")
        self.cache[rel_path] = text
        return text

    def try_get(self, rel_path: str) -> str | None:
        try:
            return self.get(rel_path)
        except Exception:
            return None


def dart_str(s: str) -> str:
    escaped = s.replace("\\", "\\\\").replace("'", "\\'").replace("$", "\\$")
    return f"'{escaped}'"


def parse_interpolator(el: ET.Element, anim_cubics: dict[str, tuple[float, float, float, float]]) -> tuple[float, float, float, float]:
    interp_attr = el.attrib.get(NS + "interpolator", "")
    if interp_attr:
        if "linear" in interp_attr:
            return (0.0, 0.0, 1.0, 1.0)
        name = interp_attr.split("/")[-1]
        if name in anim_cubics:
            return anim_cubics[name]
    for child in el:
        if child.tag == AAPT + "attr" and child.attrib.get("name") == "android:interpolator":
            for pi in child:
                if pi.tag == "pathInterpolator":
                    if NS + "controlX1" in pi.attrib:
                        return (
                            float(pi.attrib[NS + "controlX1"]),
                            float(pi.attrib[NS + "controlY1"]),
                            float(pi.attrib[NS + "controlX2"]),
                            float(pi.attrib[NS + "controlY2"]),
                        )
                    pd = pi.attrib.get(NS + "pathData", "")
                    m = re.search(
                        r"c\s*([+-]?[\d.]+)[,\s]+([+-]?[\d.]+)[,\s]+([+-]?[\d.]+)[,\s]+([+-]?[\d.]+)",
                        pd,
                        re.I,
                    )
                    if m:
                        return tuple(float(m.group(i)) for i in range(1, 5))  # type: ignore
    return (0.0, 0.0, 1.0, 1.0)


def resolve_str(val: str | None, strings: dict[str, str]) -> str | None:
    if val is None:
        return None
    if val.startswith("@string/"):
        key = val[len("@string/") :]
        return strings.get(key, val)
    return val


def parse_vector_node(el: ET.Element, strings: dict[str, str]) -> str | None:
    if el.tag == "group":
        name = el.attrib.get(NS + "name")
        px = float(el.attrib.get(NS + "pivotX", "0"))
        py = float(el.attrib.get(NS + "pivotY", "0"))
        rot = float(el.attrib.get(NS + "rotation", "0"))
        sx = float(el.attrib.get(NS + "scaleX", "1"))
        sy = float(el.attrib.get(NS + "scaleY", "1"))
        tx = float(el.attrib.get(NS + "translateX", "0"))
        ty = float(el.attrib.get(NS + "translateY", "0"))
        children = []
        for ch in el:
            c = parse_vector_node(ch, strings)
            if c:
                children.append(c)
        parts = []
        if name:
            parts.append(f"name: {dart_str(name)}")
        if px != 0:
            parts.append(f"pivotX: {px}")
        if py != 0:
            parts.append(f"pivotY: {py}")
        if rot != 0:
            parts.append(f"rotation: {rot}")
        if sx != 1:
            parts.append(f"scaleX: {sx}")
        if sy != 1:
            parts.append(f"scaleY: {sy}")
        if tx != 0:
            parts.append(f"translateX: {tx}")
        if ty != 0:
            parts.append(f"translateY: {ty}")
        parts.append(f"children: [{', '.join(children)}]")
        return f"AvdGroup({', '.join(parts)})"

    if el.tag == "clip-path":
        name = el.attrib.get(NS + "name")
        pd = resolve_str(el.attrib.get(NS + "pathData", ""), strings) or ""
        parts = []
        if name:
            parts.append(f"name: {dart_str(name)}")
        parts.append(f"pathData: {dart_str(pd)}")
        return f"AvdClipPath({', '.join(parts)})"

    if el.tag == "path":
        name = el.attrib.get(NS + "name")
        pd = resolve_str(el.attrib.get(NS + "pathData", ""), strings) or ""
        fill_col = el.attrib.get(NS + "fillColor")
        stroke_col = el.attrib.get(NS + "strokeColor")
        has_fill = bool(fill_col and fill_col != "#00000000")
        has_stroke = bool(stroke_col and stroke_col != "#00000000")
        fill_alpha = float(el.attrib.get(NS + "fillAlpha", "1"))
        stroke_alpha = float(el.attrib.get(NS + "strokeAlpha", "1"))
        stroke_width = float(el.attrib.get(NS + "strokeWidth", "0"))
        cap_raw = el.attrib.get(NS + "strokeLineCap", "butt")
        cap = {"round": "StrokeCap.round", "square": "StrokeCap.square"}.get(
            cap_raw, "StrokeCap.butt"
        )
        join_raw = el.attrib.get(NS + "strokeLineJoin", "miter")
        join = {"round": "StrokeJoin.round", "bevel": "StrokeJoin.bevel"}.get(
            join_raw, "StrokeJoin.miter"
        )
        t_start = float(el.attrib.get(NS + "trimPathStart", "0"))
        t_end = float(el.attrib.get(NS + "trimPathEnd", "1"))
        t_off = float(el.attrib.get(NS + "trimPathOffset", "0"))
        even_odd = el.attrib.get(NS + "fillType", "") == "evenOdd"

        parts = []
        if name:
            parts.append(f"name: {dart_str(name)}")
        parts.append(f"pathData: {dart_str(pd)}")
        if has_fill:
            parts.append("hasFill: true")
        if fill_alpha != 1.0:
            parts.append(f"fillAlpha: {fill_alpha}")
        if has_stroke:
            parts.append("hasStroke: true")
        if stroke_alpha != 1.0:
            parts.append(f"strokeAlpha: {stroke_alpha}")
        if stroke_width != 0.0:
            parts.append(f"strokeWidth: {stroke_width}")
        if cap != "StrokeCap.butt":
            parts.append(f"strokeCap: {cap}")
        if join != "StrokeJoin.miter":
            parts.append(f"strokeJoin: {join}")
        if t_start != 0.0:
            parts.append(f"trimStart: {t_start}")
        if t_end != 1.0:
            parts.append(f"trimEnd: {t_end}")
        if t_off != 0.0:
            parts.append(f"trimOffset: {t_off}")
        if even_odd:
            parts.append("evenOdd: true")
        return f"AvdPath({', '.join(parts)})"

    return None


def collect_animators(
    el: ET.Element,
    target: str,
    base_offset: int,
    strings: dict[str, str],
    anim_cubics: dict[str, tuple[float, float, float, float]],
    out: list[tuple[int, str]],
) -> int:
    """Recursively collects <objectAnimator> and <set> nodes, returning total span."""
    if el.tag == "set":
        seq = el.attrib.get(NS + "ordering", "together") == "sequentially"
        cur = base_offset
        max_end = base_offset
        for ch in el:
            span = collect_animators(
                ch, target, cur if seq else base_offset, strings, anim_cubics, out
            )
            if seq:
                cur += span
                max_end = max(max_end, cur)
            else:
                max_end = max(max_end, base_offset + span)
        return max_end - base_offset

    if el.tag == "objectAnimator":
        prop = el.attrib.get(NS + "propertyName", "")
        if not prop:
            return 0
        start_off = base_offset + int(el.attrib.get(NS + "startOffset", "0"))
        dur = int(el.attrib.get(NS + "duration", "0"))
        val_type = el.attrib.get(NS + "valueType", "")
        cubic = parse_interpolator(el, anim_cubics)
        c_str = f"AvdCubic({cubic[0]}, {cubic[1]}, {cubic[2]}, {cubic[3]})"

        parts = [
            f"target: {dart_str(target)}",
            f"property: {dart_str(prop)}",
        ]
        if start_off != 0:
            parts.append(f"startOffsetMs: {start_off}")
        parts.append(f"durationMs: {dur}")

        if prop == "translateXY" or NS + "pathData" in el.attrib:
            mp = resolve_str(el.attrib.get(NS + "pathData", ""), strings) or ""
            parts.append(f"motionPath: {dart_str(mp)}")
        elif val_type == "pathType" or prop == "pathData":
            vf = resolve_str(el.attrib.get(NS + "valueFrom", ""), strings) or ""
            vt = resolve_str(el.attrib.get(NS + "valueTo", ""), strings) or ""
            parts.append(f"fromPath: {dart_str(vf)}")
            parts.append(f"toPath: {dart_str(vt)}")
        else:
            vf = el.attrib.get(NS + "valueFrom")
            vt = el.attrib.get(NS + "valueTo")
            if vf is None or vt is None:
                return start_off + dur - base_offset
            try:
                parts.append(f"fromFloat: {float(vf)}")
                parts.append(f"toFloat: {float(vt)}")
            except ValueError:
                return start_off + dur - base_offset

        if cubic != (0.0, 0.0, 1.0, 1.0):
            parts.append(f"curve: {c_str}")
        repeat_count = el.attrib.get(NS + "repeatCount", "0")
        if repeat_count in ("infinite", "-1"):
            parts.append("repeatInfinite: true")
        repeat_mode = el.attrib.get(NS + "repeatMode", "")
        if repeat_mode in ("reverse", "2"):
            parts.append("repeatReverse: true")
        out.append((start_off + dur, f"AvdAnimator({', '.join(parts)})"))
        return (start_off - base_offset) + dur

    return 0


def parse_avd(
    fetcher: Fetcher,
    rel_path: str,
    strings: dict[str, str],
    anim_cubics: dict[str, tuple[float, float, float, float]],
) -> str:
    root = ET.fromstring(fetcher.get(rel_path))
    vector_el: ET.Element | None = None

    if root.tag == "vector":
        vector_el = root
    else:
        drawable_ref = root.attrib.get(NS + "drawable")
        if drawable_ref and drawable_ref.startswith("@drawable/"):
            vname = drawable_ref[len("@drawable/") :]
            vtxt = (
                fetcher.try_get(f"{ICON_REFRESH_DIR}/{vname}.xml")
                or fetcher.try_get(f"{BASE_DRAWABLE_DIR}/{vname}.xml")
                or fetcher.get(f"{CORE_DRAWABLE_DIR}/{vname}.xml")
            )
            vector_el = ET.fromstring(vtxt)
        else:
            for ch in root:
                if ch.tag == AAPT + "attr" and ch.attrib.get("name") == "android:drawable":
                    for sub in ch:
                        if sub.tag == "vector":
                            vector_el = sub
                            break

    assert vector_el is not None, f"No <vector> found for {rel_path}"
    vw = float(vector_el.attrib.get(NS + "viewportWidth", "24"))
    vh = float(vector_el.attrib.get(NS + "viewportHeight", "24"))
    nodes = []
    for ch in vector_el:
        n = parse_vector_node(ch, strings)
        if n:
            nodes.append(n)

    anim_entries: list[tuple[int, str]] = []
    for target_el in root.findall("target"):
        tname = target_el.attrib.get(NS + "name", "")
        if not tname:
            continue
        anim_ref = target_el.attrib.get(NS + "animation")
        if anim_ref and anim_ref.startswith("@anim/"):
            aname = anim_ref[len("@anim/") :]
            atxt = (
                fetcher.try_get(f"{ANIM_DIR}/{aname}.xml")
                or fetcher.get(f"{CORE_ANIM_DIR}/{aname}.xml")
            )
            collect_animators(
                ET.fromstring(atxt), tname, 0, strings, anim_cubics, anim_entries
            )
        for ch in target_el:
            if ch.tag == AAPT + "attr" and ch.attrib.get("name") == "android:animation":
                for sub in ch:
                    collect_animators(sub, tname, 0, strings, anim_cubics, anim_entries)

    total_ms = max((end for end, _ in anim_entries), default=0)
    anim_code = ",\n      ".join(code for _, code in anim_entries)
    nodes_code = ",\n      ".join(nodes)
    anim_block = (
        f"[\n      {anim_code},\n    ]" if anim_entries else "[]"
    )
    return (
        f"AvdSpec(\n"
        f"    viewportWidth: {vw},\n"
        f"    viewportHeight: {vh},\n"
        f"    totalDurationMs: {total_ms},\n"
        f"    nodes: [\n      {nodes_code},\n    ],\n"
        f"    animators: {anim_block},\n"
        f"  )"
    )


def generate_battery_glyphs(fetcher: Fetcher, out_path: Path) -> None:
    frame_kt = fetcher.get(BATTERY_FRAME_KT)
    glyph_kt = fetcher.get(BATTERY_GLYPH_KT)

    cap_m = re.search(r'capPathSpec.*?addSvg\(\s*"([^"]+)"', frame_kt, re.S)
    assert cap_m, "Could not parse capPathSpec from BatteryFrame.kt"
    cap_svg = cap_m.group(1)

    glyphs: dict[str, tuple[str, float, float]] = {}
    for m in re.finditer(
        r'data object (\w+)\s*:\s*BatteryGlyph[^{]*\{(.*?)\n    \}',
        glyph_kt,
        re.S,
    ):
        name, body = m.group(1), m.group(2)
        pm = re.search(r'addSvg\(\s*"([^"]+)"', body)
        wm = re.search(r'width(?:\s*:\s*Float)?\s*=\s*([0-9.]+)f', body)
        hm = re.search(r'height(?:\s*:\s*Float)?\s*=\s*([0-9.]+)f', body)
        if pm and wm and hm:
            glyphs[name] = (pm.group(1), float(wm.group(1)), float(hm.group(1)))

    lines = [
        "// GENERATED CODE - DO NOT MODIFY BY HAND.",
        "// Source: AOSP (android16-qpr2-release) SystemUI UnifiedBattery (Apache-2.0)",
        "// Regenerate with: python3 tool/import_aosp_icons.py",
        "",
        "class AospBatteryGlyphSpec {",
        "  const AospBatteryGlyphSpec({",
        "    required this.pathData,",
        "    required this.width,",
        "    required this.height,",
        "  });",
        "",
        "  final String pathData;",
        "  final double width;",
        "  final double height;",
        "}",
        "",
        "class AospBatteryGlyphs {",
        "  static const double bodyWidth = 24.0;",
        "  static const double bodyHeight = 13.0;",
        "  static const double bodyCornerRadius = 4.0;",
        "  static const double interGlyphPadding = 0.8;",
        "  static const double attrOverlap = 0.2;",
        "",
        f"  static const cap = AospBatteryGlyphSpec(",
        f"    pathData: {dart_str(cap_svg)},",
        f"    width: 1.5,",
        f"    height: 6.03,",
        f"  );",
        "",
    ]
    for name in [
        "Bolt",
        "Plus",
        "Zero",
        "One",
        "Two",
        "Three",
        "Four",
        "Five",
        "Six",
        "Seven",
        "Eight",
        "Nine",
    ]:
        if name not in glyphs:
            raise RuntimeError(f"Missing BatteryGlyph.{name} in upstream BatteryGlyph.kt")
        pd, w, h = glyphs[name]
        dart_name = name[0].lower() + name[1:]
        lines.extend([
            f"  static const {dart_name} = AospBatteryGlyphSpec(",
            f"    pathData: {dart_str(pd)},",
            f"    width: {w},",
            f"    height: {h},",
            "  );",
            "",
        ])

    lines.extend([
        "  static const List<AospBatteryGlyphSpec> digits = [",
        "    zero, one, two, three, four, five, six, seven, eight, nine,",
        "  ];",
        "}",
        "",
    ])
    out_path.write_text("\n".join(lines), encoding="utf-8")
    print(f"Wrote {out_path} ({len(glyphs)} glyphs)")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--base-url", default=DEFAULT_BASE_URL)
    parser.add_argument("--proxy", default=None)
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parent.parent
    fetcher = Fetcher(args.base_url, proxy=args.proxy)

    # 1. Load @string/path_* from upstream values/paths.xml
    strings: dict[str, str] = {}
    paths_root = ET.fromstring(fetcher.get(PATHS_XML))
    for s in paths_root.findall("string"):
        n = s.attrib.get("name")
        if n and s.text:
            strings[n] = s.text.strip()

    # 2. Load @anim/ease, ease_out, overshoot
    anim_cubics: dict[str, tuple[float, float, float, float]] = {}
    for aname in ["ease", "ease_out", "overshoot"]:
        txt = fetcher.try_get(f"{ANIM_DIR}/{aname}.xml")
        if not txt:
            continue
        ael = ET.fromstring(txt)
        if NS + "controlX1" in ael.attrib:
            anim_cubics[aname] = (
                float(ael.attrib[NS + "controlX1"]),
                float(ael.attrib[NS + "controlY1"]),
                float(ael.attrib[NS + "controlX2"]),
                float(ael.attrib[NS + "controlY2"]),
            )

    # 3. Generate aosp_avd_data.g.dart
    avd_lines = [
        "// GENERATED CODE - DO NOT MODIFY BY HAND.",
        "// Source: AOSP (android16-qpr2-release) SystemUI (Apache-2.0)",
        "// Regenerate with: python3 tool/import_aosp_icons.py",
        "",
        "import 'package:material_ui/material_ui.dart';",
        "import 'aosp_avd.dart';",
        "",
        "class AospAvdData {",
    ]
    for const_name, rel_path in AVD_TARGETS:
        spec_code = parse_avd(fetcher, rel_path, strings, anim_cubics)
        avd_lines.append(f"  static const {const_name} = {spec_code};")
        avd_lines.append("")
        print(f"Imported AVD: {const_name} <- {rel_path}")
    avd_lines.append("}")
    avd_lines.append("")

    avd_out = repo_root / "lib/ui/widgets/aosp_avd_data.g.dart"
    avd_out.write_text("\n".join(avd_lines), encoding="utf-8")
    print(f"Wrote {avd_out}")

    # 4. Generate aosp_battery_glyphs.g.dart
    bat_out = repo_root / "lib/ui/widgets/aosp_battery_glyphs.g.dart"
    generate_battery_glyphs(fetcher, bat_out)


if __name__ == "__main__":
    main()

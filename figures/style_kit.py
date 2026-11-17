"""
style_kit.py --- general figure-style toolkit shared by several modelling projects (fonts, sizes, colour ramps, helpers).
Only part of it is used here; plot_style.py is the module this repository's figures import.

Self-contained: no project data required. Drop this file + the fonts/ folder into any
project and you reproduce the exact manuscript look (fonts, sizes, colours, CI markings,
region hue system, EMBER map ramp).

    import style_kit as sk
    sk.load_fonts()                 # register Fira Sans (+ Spectral/Harding) ; set family
    sk.apply_rcparams()             # the one central rcParams block (usetex=False / Fira)
    colors = sk.build_state_colors(cir_by_state)   # fixed per-state colour, ranked by CIR
    cmap   = sk.EMBER                               # sequential ramp for heat maps/bars

Two render modes share these tokens:
  * Manuscript (LaTeX)  : `import sci_style` (SciencePlots 'science', Computer Modern serif).
  * Fira (slides/web)   : usetex=False, font.family="Fira Sans", mathtext="dejavusans".
The colours / sizes / layout are IDENTICAL across both; only the text renderer differs.
"""
import os, colorsys
import numpy as np
import matplotlib
import matplotlib.pyplot as plt
import matplotlib.font_manager as fm
from matplotlib.colors import LinearSegmentedColormap, to_rgb, to_hex

_HERE = os.path.dirname(os.path.abspath(__file__))
FONT_DIR = os.path.join(_HERE, "fonts")

# ════════════════════════════════════════════════════════════════════════════════
# 1. CENTRAL STYLE TOKENS  — edit here to restyle every figure in a project
# ════════════════════════════════════════════════════════════════════════════════
STYLE = dict(
    # text sizes — deliberately OVERSIZED: manuscript tiles 2-3 figures per row, so each
    # shrinks a lot and text must stay legible at final print size.
    suptitle_fs = 26,
    title_fs    = 24,
    label_fs    = 24,
    tick_fs     = 20,
    legend_fs   = 20,
    # smaller annotation sizes used inside the bar families
    ci_label_fs      = 15,   # per-bar CI mean value, printed rotated 90 deg on top of each bar
    baseline_lab_fs  = 18,   # red "no-screening baseline" numeric label
    # reference colours (NOT any region hue — kept distinct on purpose)
    model_color = "#2E7D32",   # fallback model colour when a per-state colour is absent
    obs_color   = "#E6A100",   # goldenrod — observed / reference data series
    base_color  = "#D62728",   # red — no-intervention baseline marker/line
    # lines, markers, grid
    model_lw    = 2.2,
    line_lw     = 1.8,
    marker      = "o",
    marker_ms   = 4,           # line-plot marker size ; markevery=5
    obs_ms      = 26,          # observed scatter marker size
    grid_alpha  = 0.22,        # light, non-busy gridlines
    grid_lw     = 0.5,
    grid_nbins  = 5,           # MaxNLocator cap: ~5 gridlines/axis (uniform, not dense)
    dpi         = 130,
)
FMT = "pdf"                    # ALL manuscript output is vector PDF

# India national unit identity (used wherever India appears as a bar/row among states)
INDIA_COLOR = "#7a0177"       # magenta — India highlight bar / bold tick
INDIA_BAND  = "#f3e0ef"       # pale magenta row/column band behind the India bar
ACCENT      = "#c0392b"       # single-accent "state/UT" colour (style 04)
THRESH      = "#333333"       # WHO threshold dashed line

# ════════════════════════════════════════════════════════════════════════════════
# 2. FONTS
# ════════════════════════════════════════════════════════════════════════════════
def load_fonts(font_dir=FONT_DIR, family="Fira Sans"):
    """Register the bundled TTFs with matplotlib and set the default family."""
    for f in os.listdir(font_dir):
        if f.endswith(".ttf"):
            fm.fontManager.addfont(os.path.join(font_dir, f))
    plt.rcParams["font.family"] = family
    return family

def apply_rcparams(usetex=False, family="Fira Sans"):
    """The one central rcParams block. usetex=False -> Fira/mathtext; for LaTeX use sci_style."""
    plt.rcParams.update({
        "axes.grid": True, "grid.alpha": STYLE["grid_alpha"], "grid.linewidth": STYLE["grid_lw"],
        "axes.titlesize": STYLE["title_fs"], "axes.labelsize": STYLE["label_fs"],
        "xtick.labelsize": STYLE["tick_fs"], "ytick.labelsize": STYLE["tick_fs"],
        "legend.fontsize": STYLE["legend_fs"], "font.size": STYLE["tick_fs"],
        "xtick.minor.visible": False, "ytick.minor.visible": False, "axes.grid.which": "major",
        "legend.frameon": True, "legend.facecolor": "white", "legend.edgecolor": "0.25",
        "legend.framealpha": 1.0, "legend.fancybox": False,
        "axes.unicode_minus": True,
    })
    if not usetex:
        plt.rcParams.update({"text.usetex": False, "font.family": family,
                             "mathtext.fontset": "dejavusans"})

# ════════════════════════════════════════════════════════════════════════════════
# 3. FIGURE SIZES  (figsize per figure type — keep these fixed across a paper)
# ════════════════════════════════════════════════════════════════════════════════
FIGSIZE = {
    "ranked_hbar_portrait" : (9, 12.4),    # 37-unit ranked horizontal bars (states + India)
    "ranked_vbar_landscape": (16, 8.2),    # same data, 16:9 slide, vertical bars, names @90deg
    "two_panel_timeseries" : (14, 10),     # CIR (top) + CMR (bottom) time series / alpha sweep
    "two_panel_sidebyside" : (16, 6.5),    # CIR (left) + CMR (right)
    "two_panel_curves"     : (14, 6),      # baseline projection (CIR | CMR)
    "calib_bars_4panel"    : (14, 9),      # cases/deaths/CIR/CMR vs observed
    "compartment_grid"     : (15, 15),     # 4x3 grid of all 10 compartments + CIR + CMR
    "india_map"            : (9.5, 11),    # choropleth, axis off
}

# ════════════════════════════════════════════════════════════════════════════════
# 4. SEQUENTIAL RAMPS  (heat bars + choropleth maps)
# ════════════════════════════════════════════════════════════════════════════════
# EMBER — the house custom ramp (white -> amber -> deep red). Preferred sequential map.
EMBER = LinearSegmentedColormap.from_list(
    "ember", ["#fff7ec", "#fdd49e", "#fdae61", "#f16913", "#d7301f", "#7f0000"])

def _clip(name, lo, hi):
    """Trim a matplotlib colormap to [lo,hi] of its range (drops near-black/near-white ends)."""
    c = matplotlib.colormaps[name]
    return LinearSegmentedColormap.from_list(f"{name}_c", c(np.linspace(hi, lo, 256)))

# The curated choropleth scheme catalogue (same keys used for the India-map variants).
MAP_CMAPS = {
    "01_YlOrRd":          matplotlib.colormaps["YlOrRd"],
    "02_magma_noblack":   _clip("magma", 0.24, 0.96),
    "03_inferno_noblack": _clip("inferno", 0.22, 0.96),
    "04_ember_custom":    EMBER,
    "05_plasma":          matplotlib.colormaps["plasma"],
    "06_viridis":         matplotlib.colormaps["viridis"],
    "07_cividis":         matplotlib.colormaps["cividis"],
    "08_Reds":            matplotlib.colormaps["Reds"],
    "09_YlGnBu":          matplotlib.colormaps["YlGnBu"],
    "10_Spectral_r":      matplotlib.colormaps["Spectral_r"],
    "11_RdYlGn_r":        matplotlib.colormaps["RdYlGn_r"],
    "12_turbo":           matplotlib.colormaps["turbo"],
}

def darken(c, k=0.55):
    """Edge colour for a filled bar/polygon: same hue, darker (used everywhere for edges)."""
    r, g, b = to_rgb(c); h, l, s = colorsys.rgb_to_hls(r, g, b)
    return colorsys.hls_to_rgb(h, max(0, l * k), min(1, s * 1.05))

# ════════════════════════════════════════════════════════════════════════════════
# 5. REGION HUE SYSTEM  (one fixed colour per unit, region family + CIR-ranked shade)
# ════════════════════════════════════════════════════════════════════════════════
# Each REGION owns a hue family; each unit inside it gets a shade ranked by its CIR
# (lightest = lowest CIR, darkest = highest). A unit therefore has ONE colour everywhere.
REGIONS = {
    "South":     ["Karnataka", "Kerala", "Telangana", "Andhra Pradesh",
                  "Tamil Nadu", "Puducherry", "Lakshadweep"],
    "North":     ["Jammu and Kashmir", "Haryana", "Himachal Pradesh", "Uttarakhand",
                  "Punjab", "Delhi", "Chandigarh", "Ladakh"],
    "Northeast": ["Assam", "Arunachal Pradesh", "Manipur", "Meghalaya",
                  "Mizoram", "Nagaland", "Sikkim", "Tripura"],
    "West":      ["Gujarat", "Goa", "Maharashtra", "Rajasthan",
                  "Dadra and Nagar Haveli and Daman and Diu"],
    "East":      ["Odisha", "Bihar", "West Bengal", "Jharkhand", "Andaman and Nicobar"],
    "Central":   ["Madhya Pradesh", "Uttar Pradesh", "Chhattisgarh"],
}
# region -> (light end, dark end) of its hue family
REGION_ENDS = {
    "South":     ("#cfe3f7", "#08306b"),   # blues
    "North":     ("#fdd0c0", "#7f0000"),   # reds
    "Northeast": ("#d3efcf", "#00441b"),   # greens
    "West":      ("#e3d5f0", "#3f007d"),   # purples
    "East":      ("#fddcb0", "#7f2704"),   # oranges
    "Central":   ("#c6ece8", "#00504a"),   # teal
}
REGION_LEAD = {r: ends[1] for r, ends in REGION_ENDS.items()}   # representative dark colour
_LO, _HI = 0.42, 0.92                                           # avoid too-pale / too-dark

def region_cmap(region):
    lo, hi = REGION_ENDS[region]
    return LinearSegmentedColormap.from_list(region, [lo, hi])

def region_of(state, regions=REGIONS):
    for r, sts in regions.items():
        if state in sts:
            return r
    return None

def build_state_colors(cir_by_state, regions=REGIONS):
    """Fixed per-unit hex colour: region hue family, shade ranked by CIR (low->light,high->dark).
    `cir_by_state` = {unit: scalar CIR used for ranking} (e.g. mean model CIR 2012-2019)."""
    colors = {}
    for r, sts in regions.items():
        cm = region_cmap(r)
        ordered = sorted(sts, key=lambda s: (np.isnan(cir_by_state.get(s, np.nan)),
                                             cir_by_state.get(s, np.nan)))
        pos = np.linspace(_LO, _HI, len(ordered)) if len(ordered) > 1 else [0.75]
        for st, p in zip(ordered, pos):
            colors[st] = to_hex(cm(p))
    return colors

def complement(hex_color):
    """Observed/reference series colour = complement of the unit colour (opposite hue,
    fixed S=0.62 V=0.78 so it is always vivid + legible next to the model bar)."""
    r, g, b = to_rgb(hex_color)
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    return to_hex(colorsys.hsv_to_rgb((h + 0.5) % 1.0, 0.62, 0.78))

def india_gradient_cmap():
    """India-branded sequential ramp (pale -> signature magenta) for India-only sweeps."""
    return LinearSegmentedColormap.from_list("india", ["#fce7f2", INDIA_COLOR])

# ════════════════════════════════════════════════════════════════════════════════
# 6. BAR-FAMILY COLOUR MODES  (the 5 interchangeable "styles" for a ranked bar chart)
# ════════════════════════════════════════════════════════════════════════════════
# For a ranked bar chart of `units` with values `vals` (+ booleans `is_india`, `elim`):
#   01_region_hue   : bars = state_color(unit) ; India = INDIA_COLOR
#   02_heat         : bars = EMBER(Normalize(0,vmax)(val))            [+ colorbar]
#   03_status       : green "#1a9850" if eliminated else grey "#4d4d4d"
#   04_single_accent: INDIA_COLOR for India, ACCENT for every state/UT
#   05_region_hatch : region_hue fill + "////" hatch overlay on eliminated units
# Common to all: edgecolor=darken(face), India bar gets 2.4-2.6pt INDIA_COLOR edge +
# an axvspan/axhspan INDIA_BAND behind it; WHO threshold drawn as THRESH dashed line.
BAR_STYLES = ["01_region_hue", "02_heat", "03_status", "04_single_accent", "05_region_hatch"]
STATUS_ELIM = "#1a9850"; STATUS_NOT = "#4d4d4d"

# ════════════════════════════════════════════════════════════════════════════════
# 7. CI / BASELINE MARKINGS  (how uncertainty is always drawn)
# ════════════════════════════════════════════════════════════════════════════════
ERRKW = dict(ecolor="0.25", elinewidth=1.0, capsize=2.5)   # bar yerr/xerr style
# - Bars: yerr = 95% CI half-width, capsize ~2.5-3, ecolor 0.25; mean value printed on top
#   rotated 90 deg at STYLE["ci_label_fs"].
# - Curves: fill_between(low, high, alpha=0.15-0.25) band in the line's colour.
# - Per-year no-intervention baseline: short red (base_color) dashed hline over each
#   year-group with the numeric value annotated above in bold at baseline_lab_fs.
# CI convention: 95% CI from the stochastic ensemble = (mean, 2.5th pct, 97.5th pct);
# half-width = (p97.5 - p2.5)/2. Rates via the INFLOW method before taking percentiles.

if __name__ == "__main__":
    load_fonts(); apply_rcparams()
    print("style_kit loaded. family=", plt.rcParams["font.family"])
    print("regions:", list(REGIONS), "| EMBER + 12 map schemes | 8 figsizes")

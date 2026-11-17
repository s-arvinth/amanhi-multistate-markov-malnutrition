"""
plot_style.py --- the single style module for every figure in this repository.  Built on style_kit.py (the house toolkit): same fonts,
sizes, rcParams, EMBER ramp, hue families, CI conventions and helpers, plus the
entity colour dictionaries for THIS project (nutrition states, sites, strata,
model variants) and the grid-layout composer used for every multi-panel figure.

    import plot_style as ps
    ps.setup()                       # fonts + rcParams, once per script
    fig, axes = ps.grid_figure(...)  # house grid: frame, grey header strips, cell borders
    ps.save(fig, "Figures/Main/occupancy_all_sites")   # -> .pdf (vector) + .png (300 dpi)

No figure script sets sizes or colours inline.  Everything comes from here.
"""
import os, sys, colorsys
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.font_manager as fm
from matplotlib.colors import LinearSegmentedColormap, to_rgb, to_hex, Normalize, TwoSlopeNorm
from matplotlib.ticker import MaxNLocator
from matplotlib.patches import Rectangle

_HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, _HERE)
import style_kit as sk                                # the house toolkit: fonts, sizes, colour ramps

FONT_DIR = os.path.join(_HERE, "fonts")               # Fira Sans, bundled so every machine draws the same figure
STYLE, FIGSIZE, EMBER, ERRKW = sk.STYLE, dict(sk.FIGSIZE), sk.EMBER, sk.ERRKW
darken, complement = sk.darken, sk.complement
FAMILY_ENDS = sk.REGION_ENDS                           # Blues/Reds/Greens/Purples/Oranges/Teal
BASE_COLOR, OBS_COLOR, THRESH = STYLE["base_color"], STYLE["obs_color"], sk.THRESH
HIGHLIGHT, HIGHLIGHT_BAND, ACCENT = sk.INDIA_COLOR, sk.INDIA_BAND, sk.ACCENT   # pooled / overall unit
STATUS_GOOD, STATUS_NOT = sk.STATUS_ELIM, sk.STATUS_NOT

# Project figure sizes (added to the house dict; existing keys unchanged)
FIGSIZE.update({
    "heatmap_single"      : (11, 9.5),    # one 7x9 transition matrix + colourbar
    "heatmap_row3"        : (22, 8.5),    # three matrices side by side, one colourbar
    "occupancy_single"    : (12, 7),      # one occupancy / prevalence panel
    "forest"              : (11, 9),      # hazard-ratio forest plot
    "ranked_hbar_portrait": (9, 12.4),
    "small_multiples_3x3" : (18, 15),
    "model_compare"       : (12, 8),
    "swatch"              : (14, 10),
})

# ---------------------------------------------------------------------------------
# 1. Entities and display names (no internal codes anywhere on a figure)
# ---------------------------------------------------------------------------------
STATES = ["N", "U", "S", "W", "US", "UW", "USW", "D", "L"]
LIVING = STATES[:7]
STATE_NAMES = {"N": "Normal", "U": "Underweight", "S": "Stunted", "W": "Wasted",
               "US": "Underweight + stunted", "UW": "Underweight + wasted",
               "USW": "Underweight + stunted + wasted", "D": "Died", "L": "Lost to follow-up"}
STATE_SHORT = {"N": "Normal", "U": "Underwt", "S": "Stunted", "W": "Wasted",
               "US": "Underwt+stunted", "UW": "Underwt+wasted", "USW": "All three", "D": "Died", "L": "Lost"}
# One fixed colour per state, everywhere.  Normal = calm teal; the six
# undernutrition states step through EMBER by number of deficits (single
# deficits amber->orange->red, double deficits dark reds, triple deepest);
# absorbing states are greys so they recede.
STATE_COLORS = {"N": "#00504a", "U": "#fdae61", "S": "#f16913", "W": "#d7301f",
                "US": "#a50f15", "UW": "#7f0000", "USW": "#4a0000", "D": "#4d4d4d", "L": "#9e9e9e"}

SITES = ["Bangladesh", "Pakistan", "Tanzania"]
SITE_COLORS = {"Bangladesh": "#08306b", "Pakistan": "#7f2704", "Tanzania": "#00441b"}   # Blues / Oranges / Greens leads
SITE_FAMILY = {"Bangladesh": "South", "Pakistan": "East", "Tanzania": "Northeast"}         # family keys in FAMILY_ENDS
POOLED = "All sites"                                                                     # the highlight unit (magenta)

# Model variants: one class per hue family, shade by variant
MODEL_COLORS = {
    "Null (no covariates)"        : BASE_COLOR,     # reference, dashed
    "Constant rates"              : "#08306b",      # primary, Blues dark
    "Age-varying rates (6, 12 mo)": "#00441b",      # Greens dark
    "Age-varying rates (3, 6, 12, 18 mo)": "#41ab5d",  # Greens mid
    "Site-specific models"        : "#3f007d",      # Purples
}
MODEL_LABEL = {"homogeneous": "Constant rates", "pci_6_12": "Age-varying rates (6, 12 mo)",
               "pci_3_6_12_18": "Age-varying rates (3, 6, 12, 18 mo)"}

# Covariate level display names (data codes -> words) and family per covariate
COVARIATE_NAMES = {"SITE": "Site", "baby_sex": "Sex", "medu_cat": "Maternal education",
                   "season": "Season of visit", "BIRTH_CAT": "Birth category"}
LEVEL_NAMES = {
    "baby_sex": {"1": "Male", "2": "Female"},
    "medu_cat": {"No Education": "No schooling", "Upto 10 Years": "Up to 10 years", "10+ years": "More than 10 years"},
    "BIRTH_CAT": {"PT+SGA": "Preterm, small for gestational age", "PT+AGA": "Preterm, appropriate for gestational age",
                  "TRM+SGA": "Term, small for gestational age", "TRM+AGA": "Term, appropriate for gestational age",
                  "PT-SGA": "Preterm, small for gestational age", "PT-AGA": "Preterm, appropriate for gestational age",
                  "TRM-SGA": "Term, small for gestational age", "TRM-AGA": "Term, appropriate for gestational age"},
    "season": {"dry": "Dry season", "wet": "Wet season"},
    "SITE": {"Bangladesh": "Bangladesh", "Pakistan": "Pakistan", "Tanzania": "Tanzania"},
}
LEVEL_SHORT = {"BIRTH_CAT": {"PT+SGA": "Preterm SGA", "PT+AGA": "Preterm AGA", "TRM+SGA": "Term SGA", "TRM+AGA": "Term AGA",
                             "PT-SGA": "Preterm SGA", "PT-AGA": "Preterm AGA", "TRM-SGA": "Term SGA", "TRM-AGA": "Term AGA"}}
COVARIATE_FAMILY = {"SITE": None, "baby_sex": "West", "medu_cat": "Central", "season": "East", "BIRTH_CAT": "North"}
LEVEL_ORDER = {"baby_sex": ["1", "2"], "medu_cat": ["No Education", "Upto 10 Years", "10+ years"],
               "BIRTH_CAT": ["TRM+AGA", "PT+AGA", "TRM+SGA", "PT+SGA"], "season": ["dry", "wet"], "SITE": SITES}

def level_name(cov, lev, short=False):
    lev = str(lev)
    if short and cov in LEVEL_SHORT and lev in LEVEL_SHORT[cov]: return LEVEL_SHORT[cov][lev]
    return LEVEL_NAMES.get(cov, {}).get(lev, lev)

def family_shades(family, n, lo=0.42, hi=0.92):
    """n shades of a hue family, light -> dark (rank order = severity / risk)."""
    cm = sk.region_cmap(family)
    pos = np.linspace(lo, hi, n) if n > 1 else [0.75]
    return [to_hex(cm(p)) for p in pos]

def level_colors(cov):
    """Fixed colour per covariate level: family hue, shade ranked by LEVEL_ORDER (low risk light -> high risk dark)."""
    if cov == "SITE": return dict(SITE_COLORS)
    levs = LEVEL_ORDER[cov]
    return dict(zip(levs, family_shades(COVARIATE_FAMILY[cov], len(levs))))

# ---------------------------------------------------------------------------------
# 2. Setup, grid, legend, save
# ---------------------------------------------------------------------------------
def setup():
    sk.load_fonts(FONT_DIR); sk.apply_rcparams()
    f = fm.findfont("Fira Sans")
    assert "Fira" in os.path.basename(f), f"Fira Sans not resolved: {f}"
    plt.rcParams["pdf.fonttype"] = 42; plt.rcParams["ps.fonttype"] = 42   # embed as TrueType
    return f

def grid(ax, axis="both", nbins=None):
    nb = nbins or STYLE["grid_nbins"]
    ax.grid(True, which="major", axis=axis, alpha=STYLE["grid_alpha"], lw=STYLE["grid_lw"])
    ax.minorticks_off()
    if axis in ("both", "y"): ax.yaxis.set_major_locator(MaxNLocator(nbins=nb))
    if axis in ("both", "x") and ax.get_xscale() == "linear" and not ax.xaxis.get_major_formatter().__class__.__name__.startswith("Fixed"):
        try: ax.xaxis.set_major_locator(MaxNLocator(nbins=nb))
        except Exception: pass

def legend_above(ax, ncol=None, handles=None, labels=None, **kw):
    h, l = ax.get_legend_handles_labels() if handles is None else (handles, labels)
    ncol = ncol or min(len(l), 4)
    leg = ax.legend(h, l, loc="lower center", bbox_to_anchor=(0.5, 1.0), ncol=ncol, columnspacing=1.0,
                    handletextpad=0.4, borderaxespad=0.2, **kw)
    return leg

def legend_right(ax, **kw):
    return ax.legend(loc="center left", bbox_to_anchor=(1.01, 0.5), **kw)

def headroom(ax, k=1.22):
    lo, hi = ax.get_ylim(); ax.set_ylim(lo, hi * k)

def ci_band(ax, x, lo, hi, color, alpha=0.2):
    return ax.fill_between(x, lo, hi, color=color, alpha=alpha, lw=0, zorder=1)

def line(ax, x, y, color, label=None, lw=None, ls="-", markevery=5, zorder=3, **kw):
    return ax.plot(x, y, color=color, lw=lw or STYLE["model_lw"], ls=ls, marker=STYLE["marker"],
                   ms=STYLE["marker_ms"], markevery=markevery, label=label, zorder=zorder, **kw)[0]

def observed(ax, x, y, color, label="Observed", **kw):
    return ax.scatter(x, y, s=STYLE["obs_ms"], color=color, zorder=5, label=label, **kw)

def bar_with_ci(ax, x, mean, lo=None, hi=None, color=None, width=0.6, label=None, value_fmt="{:.1f}", labels=True, **kw):
    face = color or STYLE["model_color"]
    err = None if lo is None else np.vstack([np.asarray(mean) - np.asarray(lo), np.asarray(hi) - np.asarray(mean)])
    bars = ax.bar(x, mean, width=width, color=face, edgecolor=[darken(c) for c in (face if isinstance(face, list) else [face] * len(x))],
                  yerr=err, error_kw=dict(lw=1, ecolor="k", capsize=3), label=label, alpha=0.9, **kw)
    if labels:
        top = np.asarray(mean) if hi is None else np.asarray(hi)
        for xi, m, t in zip(x, mean, top):
            ax.text(xi, t, value_fmt.format(m), ha="center", va="bottom", rotation=90, fontsize=STYLE["ci_label_fs"], color="0.15")
    return bars

def baseline_mark(ax, x0, x1, value, label=None):
    ax.plot([x0, x1], [value, value], color=BASE_COLOR, ls="--", lw=STYLE["line_lw"], zorder=7)
    ax.annotate(f"{value:.1f}" if label is None else label, ((x0 + x1) / 2, value), xytext=(0, 4), textcoords="offset points",
                ha="center", va="bottom", color=BASE_COLOR, fontsize=STYLE["baseline_lab_fs"], fontweight="bold", zorder=8)

def reference_line(ax, value, axis="y", color=THRESH):
    (ax.axhline if axis == "y" else ax.axvline)(value, color=color, ls="--", lw=1.4, zorder=2)

def highlight_band(ax, y, half=0.5, axis="y"):
    (ax.axhspan if axis == "y" else ax.axvspan)(y - half, y + half, color=HIGHLIGHT_BAND, zorder=0)

def _lum(c):
    r, g, b = to_rgb(c); return 0.2126 * r + 0.7152 * g + 0.0722 * b

def heatmap(ax, M, row_labels, col_labels, cmap=None, vmin=0, vmax=None, fmt="{:.0f}", annotate=True,
            cbar=True, cbar_label="Transition probability (%)", fs=None, row_colors=None, col_colors=None, diverging=False, xrot=60):
    """Annotated matrix: square cells, thin white borders, white text on dark cells.  M is numeric (rows = from, cols = to)."""
    M = np.asarray(M, float)
    if diverging:
        lim = np.nanmax(np.abs(M)) if vmax is None else vmax
        norm = TwoSlopeNorm(vcenter=0, vmin=-lim, vmax=lim); cmap = cmap or "RdBu_r"
    else:
        norm = Normalize(vmin=vmin, vmax=np.nanmax(M) if vmax is None else vmax); cmap = cmap or EMBER
    im = ax.pcolormesh(np.arange(M.shape[1] + 1), np.arange(M.shape[0] + 1), M, cmap=cmap, norm=norm,
                       edgecolors="white", linewidth=1.2)
    ax.set_aspect("equal"); ax.invert_yaxis()
    ax.set_xticks(np.arange(M.shape[1]) + 0.5); ax.set_xticklabels(col_labels, rotation=xrot, ha="right" if xrot else "center", rotation_mode="anchor" if xrot else "default")
    ax.set_yticks(np.arange(M.shape[0]) + 0.5); ax.set_yticklabels(row_labels)
    ax.grid(False); ax.tick_params(length=0)
    for s in ax.spines.values(): s.set_visible(False)
    if annotate:
        fs = fs or STYLE["ci_label_fs"] + 1
        for i in range(M.shape[0]):
            for j in range(M.shape[1]):
                v = M[i, j]
                if np.isnan(v): continue
                rgba = matplotlib.colormaps[cmap](norm(v)) if isinstance(cmap, str) else cmap(norm(v))
                txt = fmt.format(v) if (abs(v) >= 0.5 or diverging) else "<1"
                ax.text(j + 0.5, i + 0.5, txt, ha="center", va="center", fontsize=fs, color="white" if _lum(rgba) < 0.45 else "0.15")
    if row_colors:
        for i, c in enumerate(row_colors): ax.add_patch(Rectangle((-0.3, i + 0.05), 0.2, 0.9, color=c, clip_on=False, lw=0))
        ax.tick_params(axis="y", pad=14)
    if col_colors:
        for j, c in enumerate(col_colors): ax.add_patch(Rectangle((j + 0.05, M.shape[0] + 0.1), 0.9, 0.2, color=c, clip_on=False, lw=0))
        ax.tick_params(axis="x", pad=14)
    cb = None
    if cbar:
        cb = plt.colorbar(im, ax=ax, fraction=0.046, pad=0.04); cb.set_label(cbar_label)
        cb.locator = MaxNLocator(nbins=STYLE["grid_nbins"]); cb.update_ticks(); cb.outline.set_linewidth(0.6)
    return im, cb

def forest(ax, labels, est, lo, hi, colors=None, ref=1.0, log=True, print_values=True, marker_size=9):
    """Horizontal forest plot: point in model colour, CI whiskers, dashed reference line, optional 'est [lo, hi]' text at right."""
    y = np.arange(len(labels))[::-1]
    colors = colors or [MODEL_COLORS["Constant rates"]] * len(labels)
    for yi, e, l, h, c in zip(y, est, lo, hi, colors):
        if not (np.isnan(l) or np.isnan(h)): ax.plot([l, h], [yi, yi], color=c, lw=1.6, solid_capstyle="round", zorder=3)
        ax.plot(e, yi, marker="o", ms=marker_size, color=c, mec=darken(c), mew=0.8, zorder=4)
    reference_line(ax, ref, axis="x")
    ax.set_yticks(y); ax.set_yticklabels(labels)
    if log:
        ax.set_xscale("log")
        ticks = [t for t in [0.1, 0.25, 0.5, 1, 2, 4, 10] if ax.get_xlim()[0] * 0.95 <= t <= ax.get_xlim()[1] * 1.05]
        ax.set_xticks(ticks); ax.set_xticklabels([f"{t:g}" for t in ticks]); ax.minorticks_off()
    ax.grid(True, which="major", axis="x", alpha=STYLE["grid_alpha"], lw=STYLE["grid_lw"]); ax.grid(False, axis="y")
    ax.set_ylim(-0.6, len(labels) - 0.4)
    if print_values:
        for yi, e, l, h in zip(y, est, lo, hi):
            s = f"{e:.2f}" + ("" if np.isnan(l) else f" [{l:.2f}, {h:.2f}]")
            ax.text(1.02, yi, s, transform=ax.get_yaxis_transform(), ha="left", va="center", fontsize=STYLE["ci_label_fs"], color="0.15", clip_on=False)
    return y

# ---------------------------------------------------------------------------------
# 3. The house grid layout: outer frame, grey header strips, rotated row titles,
#    optional full-width banners, thin borders around every cell, panels inside.
# ---------------------------------------------------------------------------------
HEADER_FILL, HEADER_EDGE, FRAME_LW, CELL_LW = "#e9e9e9", "0.35", 1.6, 0.8

def grid_figure(nrows, ncols, col_titles=None, row_titles=None, figsize=None, banners=None,
                wspace=0.08, hspace=0.10, left=0.07, right=0.985, top=0.93, bottom=0.08,
                header_h=0.045, rowstrip_w=0.035, title_fs=None, sharex=False, sharey=False, pad=(0.14, 0.04, 0.16, 0.06)):
    """Returns (fig, axes[nrows][ncols]).  Column titles sit in grey strips across the top of each column,
    row titles rotated in grey strips at the left of each row; `banners` = {row_index: text} draws a
    full-width grey banner above that row.  Every cell gets a thin border; the whole grid an outer frame."""
    figsize = figsize or (6.5 * ncols + 1.5, 5.2 * nrows + 1)
    fig = plt.figure(figsize=figsize)
    tfs = title_fs or STYLE["title_fs"]
    col_titles = col_titles or [None] * ncols; row_titles = row_titles or [None] * nrows; banners = banners or {}
    # vertical budget: optional banners take header_h each
    n_ban = len(banners)
    usable_h = top - bottom - (header_h if any(col_titles) else 0) - n_ban * header_h
    usable_w = right - left - (rowstrip_w if any(row_titles) else 0)
    cell_h = (usable_h - hspace * (nrows - 1) * usable_h / nrows) / nrows
    gap_h = hspace * usable_h / nrows
    cell_w = (usable_w - wspace * (ncols - 1) * usable_w / ncols) / ncols
    gap_w = wspace * usable_w / ncols
    x0 = left + (rowstrip_w if any(row_titles) else 0)
    y_cursor = top - (header_h if any(col_titles) else 0)
    # column header strips
    if any(col_titles):
        for j, t in enumerate(col_titles):
            xx = x0 + j * (cell_w + gap_w)
            fig.patches.append(Rectangle((xx, top - header_h), cell_w, header_h, transform=fig.transFigure, fc=HEADER_FILL, ec=HEADER_EDGE, lw=CELL_LW))
            if t: fig.text(xx + cell_w / 2, top - header_h / 2, t, ha="center", va="center", fontsize=tfs, fontweight="semibold")
    axes = []
    for i in range(nrows):
        if i in banners:
            fig.patches.append(Rectangle((left, y_cursor - header_h), right - left, header_h, transform=fig.transFigure, fc=HEADER_FILL, ec=HEADER_EDGE, lw=CELL_LW))
            fig.text((left + right) / 2, y_cursor - header_h / 2, banners[i], ha="center", va="center", fontsize=tfs, fontweight="semibold")
            y_cursor -= header_h
        yy = y_cursor - cell_h
        if any(row_titles):
            fig.patches.append(Rectangle((left, yy), rowstrip_w, cell_h, transform=fig.transFigure, fc=HEADER_FILL, ec=HEADER_EDGE, lw=CELL_LW))
            if row_titles[i]: fig.text(left + rowstrip_w / 2, yy + cell_h / 2, row_titles[i], ha="center", va="center", rotation=90, fontsize=tfs, fontweight="semibold")
        row = []
        for j in range(ncols):
            xx = x0 + j * (cell_w + gap_w)
            fig.patches.append(Rectangle((xx, yy), cell_w, cell_h, transform=fig.transFigure, fc="none", ec=HEADER_EDGE, lw=CELL_LW))
            # panel inside the cell with padding for tick labels / axis labels
            pad_l, pad_r, pad_b, pad_t = pad[0] * cell_w, pad[1] * cell_w, pad[2] * cell_h, pad[3] * cell_h
            ax = fig.add_axes([xx + pad_l, yy + pad_b, cell_w - pad_l - pad_r, cell_h - pad_b - pad_t])
            ax.set_title("")
            row.append(ax)
        axes.append(row)
        y_cursor = yy - gap_h
    fig.patches.append(Rectangle((left, bottom), right - left, top - bottom, transform=fig.transFigure, fc="none", ec=HEADER_EDGE, lw=FRAME_LW))
    if sharex or sharey:
        flat = [a for r in axes for a in r]
        for a in flat[1:]:
            if sharex: a.sharex(flat[0])
            if sharey: a.sharey(flat[0])
    return fig, axes

def save(fig, path_noext, png=True, dpi=300, transparent=False):
    """Vector PDF always, plus a 300-dpi PNG.  transparent=True writes the figure without its white background."""
    os.makedirs(os.path.dirname(os.path.abspath(path_noext)), exist_ok=True)
    kw = dict(bbox_inches="tight", pad_inches=0.04); kw.update(dict(transparent=True) if transparent else dict(facecolor="white"))
    fig.savefig(path_noext + ".pdf", **kw)
    if png: fig.savefig(path_noext + ".png", dpi=dpi, **kw)
    plt.close(fig)
    return path_noext + ".pdf"

def swatch(path_noext):
    setup()
    fig = plt.figure(figsize=FIGSIZE["swatch"])
    def row(y, title, items, h=0.07):
        fig.text(0.03, y + h / 2, title, va="center", fontsize=18, fontweight="semibold")
        n = len(items); w = 0.78 / n
        for k, (lab, c) in enumerate(items):
            x = 0.20 + k * w
            fig.patches.append(Rectangle((x, y), w * 0.94, h, transform=fig.transFigure, fc=c, ec=darken(c), lw=1))
            fig.text(x + w * 0.47, y - 0.012, lab, ha="center", va="top", fontsize=11)
    row(0.88, "Nutrition states", [(STATE_SHORT[s], STATE_COLORS[s]) for s in STATES])
    row(0.74, "Sites", [(s, SITE_COLORS[s]) for s in SITES] + [(POOLED, HIGHLIGHT)])
    row(0.60, "Model variants", [(k, v) for k, v in MODEL_COLORS.items()])
    for i, (cov, fam) in enumerate([("BIRTH_CAT", "North"), ("medu_cat", "Central"), ("baby_sex", "West"), ("season", "East")]):
        lc = level_colors(cov)
        row(0.46 - i * 0.11, COVARIATE_NAMES[cov], [(level_name(cov, l, short=True), lc[l]) for l in LEVEL_ORDER[cov]], h=0.06)
    # EMBER + roles
    ax = fig.add_axes([0.20, 0.03, 0.40, 0.045]); ax.set_axis_off()
    ax.imshow(np.linspace(0, 1, 256)[None, :], aspect="auto", cmap=EMBER); fig.text(0.03, 0.055, "EMBER (magnitude)", va="center", fontsize=18, fontweight="semibold")
    roles = [("Reference / null", BASE_COLOR), ("Observed", OBS_COLOR), ("Threshold", THRESH), ("Highlight band", HIGHLIGHT_BAND)]
    for k, (lab, c) in enumerate(roles):
        x = 0.63 + k * 0.09
        fig.patches.append(Rectangle((x, 0.03), 0.08, 0.045, transform=fig.transFigure, fc=c, ec=darken(c), lw=1)); fig.text(x + 0.04, 0.018, lab, ha="center", va="top", fontsize=10)
    return save(fig, path_noext)

if __name__ == "__main__":
    print("font:", setup())
    print(swatch(os.path.join(_HERE, "output", "style_swatch")))

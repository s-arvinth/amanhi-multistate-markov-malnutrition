"""amm_figures.py --- every figure of this repository, user plots and paper figures alike.

One drawing function per kind of plot.  A function takes a matplotlib axis and tables written
by the R package, so the same code draws a figure for the paper and for any model or child
profile a reader chooses.  The paper figures are fixed recipes at the bottom of this file.

Tables come from:
    exec/amm paper tables --out=paper/tables        (model-based tables, from the parameters)
    inst/extdata/published, inst/extdata/observed   (tables that needed the individual data)

Run:  python figures/amm_figures.py [figure ...] [--tables=paper/tables] [--out=paper/figures] [--transparent]
"""
import os, sys, numpy as np, pandas as pd
HERE = os.path.dirname(os.path.abspath(__file__)); REPO = os.path.dirname(HERE); sys.path.insert(0, HERE)
import plot_style as ps
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch, FancyArrowPatch, Rectangle
from matplotlib.transforms import Bbox

ps.setup()
S, SN, SS = ps.STATE_COLORS, ps.STATE_NAMES, ps.STATE_SHORT
LS, TS, LGS, TTL = 14, 12, 11, 16                       # label, tick, legend and title sizes (points)
HEADER_FILL, EDGE = "#dedede", "black"
OPT = dict(tables=os.path.join(REPO, "paper", "tables"), out=os.path.join(REPO, "paper", "figures"), transparent=False)
EXT = os.path.join(REPO, "inst", "extdata")

# names used by the R package -> keys of the style dictionaries in plot_style.py
_VAR = {"site": "SITE", "sex": "baby_sex", "maternal_education": "medu_cat", "season": "season", "birth_category": "BIRTH_CAT"}
_LEV = {"male": "1", "female": "2", "none": "No Education", "up to 10 years": "Upto 10 Years", "more than 10 years": "10+ years",
        "preterm SGA": "PT+SGA", "preterm AGA": "PT+AGA", "term SGA": "TRM+SGA", "term AGA": "TRM+AGA"}
_LEV_BACK = {v: k for k, v in _LEV.items()}
def level_order(var): return [_LEV_BACK.get(l, l) for l in ps.LEVEL_ORDER[_VAR[var]]]
def level_colors(var): return {_LEV_BACK.get(k, k): v for k, v in ps.level_colors(_VAR[var]).items()}
def level_name(var, lev): return ps.level_name(_VAR[var], _LEV.get(lev, lev), short=True)
def var_name(var): return ps.COVARIATE_NAMES[_VAR[var]]
def table(name): return pd.read_csv(os.path.join(OPT["tables"], name + ".csv"))
def shipped(*p): return pd.read_csv(os.path.join(EXT, *p), low_memory=False)
def save(fig, name): return ps.save(fig, os.path.join(OPT["out"], name), transparent=OPT["transparent"])

# =============================================================================== layout
class Grid:
    """Table layout: grey header cells across the top, grey rotated row titles on the left, thin black borders.
    cells[i][j] = (x0, y0, w, h) in figure fraction.  finalize() scales each panel to fill its cell and centres it."""
    def __init__(self, nrows, ncols, col_titles=None, row_titles=None, figsize=(16, 10), header_h=0.6, strip_w=0.55, margin=0.12, pad=0.22, title_fs=TTL, border=True):
        self.fig = plt.figure(figsize=figsize); W, H = figsize; self.nrows, self.ncols = nrows, ncols
        hh = header_h / H if col_titles else 0.0; sw = strip_w / W if row_titles else 0.0; m = margin / W; mh = margin / H
        x0 = m + sw; y1 = 1 - mh - hh; cw = (1 - m - x0) / ncols; ch = (y1 - mh) / nrows; self.cells, self.axes = [], []; lw = 1.2
        if col_titles:
            for j, t in enumerate(col_titles):
                self.fig.patches.append(Rectangle((x0 + j * cw, y1), cw, hh, transform=self.fig.transFigure, fc=HEADER_FILL, ec=EDGE, lw=lw, zorder=-5))
                self.fig.text(x0 + (j + 0.5) * cw, y1 + hh / 2, t, ha="center", va="center", fontsize=title_fs, fontweight="bold")
            if row_titles: self.fig.patches.append(Rectangle((m, y1), sw, hh, transform=self.fig.transFigure, fc=HEADER_FILL, ec=EDGE, lw=lw, zorder=-5))
        for i in range(nrows):
            yy = y1 - (i + 1) * ch
            if row_titles:
                self.fig.patches.append(Rectangle((m, yy), sw, ch, transform=self.fig.transFigure, fc=HEADER_FILL, ec=EDGE, lw=lw, zorder=-5))
                self.fig.text(m + sw / 2, yy + ch / 2, row_titles[i], ha="center", va="center", rotation=90, fontsize=title_fs, fontweight="bold")
            row_c, row_a = [], []
            for j in range(ncols):
                xx = x0 + j * cw
                if border: self.fig.patches.append(Rectangle((xx, yy), cw, ch, transform=self.fig.transFigure, fc="none", ec=EDGE, lw=lw, zorder=-5))
                row_c.append((xx, yy, cw, ch)); row_a.append(self.fig.add_axes([xx + pad * cw, yy + pad * ch, cw * (1 - 2 * pad), ch * (1 - 2 * pad)]))
            self.cells.append(row_c); self.axes.append(row_a)
    def finalize(self, inner=0.03, iters=6):
        self.fig.canvas.draw(); r = self.fig.canvas.get_renderer(); W, H = self.fig.get_size_inches() * self.fig.dpi
        def tbox(ax):
            tb = ax.get_tightbbox(r); return Bbox([[tb.x0 / W, tb.y0 / H], [tb.x1 / W, tb.y1 / H]])
        for i in range(self.nrows):
            for j in range(self.ncols):
                ax = self.axes[i][j]; cx, cy, cw, ch = self.cells[i][j]; aw, ah = cw * (1 - 2 * inner), ch * (1 - 2 * inner)
                for _ in range(iters):
                    tb = tbox(ax); p = ax.get_position()
                    sx = max((aw - (tb.width - p.width)) / p.width, 0.2); sy = max((ah - (tb.height - p.height)) / p.height, 0.2); sc = sx if abs(sx - 1) > abs(sy - 1) else sy
                    if abs(sx - 1) > 0.004 or abs(sy - 1) > 0.004: ax.set_position([p.x0, p.y0, p.width * sx, p.height * sy]); self.fig.canvas.draw()
                    tb = tbox(ax); p = ax.get_position()
                    ax.set_position([p.x0 + (cx + cw / 2) - (tb.x0 + tb.width / 2), p.y0 + (cy + ch / 2) - (tb.y0 + tb.height / 2), p.width, p.height]); self.fig.canvas.draw()
                    if abs(sc - 1) <= 0.004: break
        return self.fig

def style_axes(ax, grid=True):
    ax.tick_params(labelsize=TS); ax.xaxis.label.set_size(LS); ax.yaxis.label.set_size(LS)
    for s in ax.spines.values(): s.set_linewidth(0.8); s.set_color("0.15")
    (ax.grid(True, which="major", color="#e4e4e4", alpha=1.0, lw=0.6) if grid else ax.grid(False)); ax.minorticks_off(); ax.set_axisbelow(True)
def legend_in(ax, loc="best", **kw): return ax.legend(loc=loc, fontsize=LGS, frameon=True, facecolor="white", edgecolor="0.25", framealpha=1.0, fancybox=False, **kw)
def box(ax, xy, w, h, text, fc, ec, size, tc="white", r=0.02):
    ax.add_patch(FancyBboxPatch(xy, w, h, boxstyle=f"round,pad=0,rounding_size={r}", fc=fc, ec=ec, lw=1.6))
    ax.text(xy[0] + w / 2, xy[1] + h / 2, text, ha="center", va="center", fontsize=size, fontweight="bold", color=tc)
def arrow(ax, p0, p1, color="black", lw=1.8, ms=18): ax.add_patch(FancyArrowPatch(p0, p1, arrowstyle="-|>", mutation_scale=ms, color=color, lw=lw, shrinkA=0, shrinkB=0))

# =============================================================================== drawing functions (shared by user plots and paper figures)
def draw_state_diagram(ax, transitions, principal=None, dark=False):
    """The nine-state model.  transitions: data frame with columns from, to (allowed transitions).  dark=True draws for a dark page."""
    ink, strong_c, weak_c, bg = ("white", "0.92", "0.42", "#0d1117") if dark else ("black", "0.2", "0.72", "white")
    principal = principal or {("N", "S"), ("S", "N"), ("N", "U"), ("U", "N"), ("N", "W"), ("W", "N"), ("U", "US"), ("S", "US"), ("US", "S"), ("U", "UW"), ("UW", "U"), ("UW", "N"), ("US", "USW"), ("USW", "US"), ("W", "UW")}
    ax.set_xlim(0, 1); ax.set_ylim(0, 1); ax.axis("off"); ax.set_aspect("equal")
    order = ["N", "UW", "W", "USW", "U", "US", "S"]; cx, cy, rad, bw = 0.50, 0.585, 0.33, 0.12
    pos = {st: (cx + rad * np.cos(np.pi / 2 - 2 * np.pi * k / 7), cy + rad * np.sin(np.pi / 2 - 2 * np.pi * k / 7)) for k, st in enumerate(order)}
    for a, b in zip(transitions["from"], transitions["to"]):
        if a in ("D", "L") or b in ("D", "L"): continue
        p0 = np.array(pos[a]); p1 = np.array(pos[b]); d = p1 - p0; d /= np.linalg.norm(d); off = np.array([-d[1], d[0]]) * 0.013; strong = (a, b) in principal
        arrow(ax, tuple(p0 + d * bw * 0.78 + off), tuple(p1 - d * bw * 0.78 + off), color=strong_c if strong else weak_c, lw=2.2 if strong else 0.9, ms=16 if strong else 10)
    for st in order:
        x, y = pos[st]; box(ax, (x - bw / 2, y - bw / 2), bw, bw, st, S[st], ps.darken(S[st]), 30, tc="white" if st != "U" else "0.1")
        ax.text(x, y - bw / 2 - 0.022, SN[st] if st != "USW" else "Underweight +\nstunted + wasted", ha="center", va="top", fontsize=14.5, color=ink, fontweight="semibold", bbox=dict(fc=bg, ec="none", pad=1.5))
    for st, lab, x in [("D", "Died", 0.24), ("L", "Lost to follow-up", 0.76)]: box(ax, (x - 0.14, 0.03), 0.28, 0.10, lab, S[st], ps.darken(S[st]), 24)
    ax.text(0.50, 0.08, "entered from every\nnutritional state", ha="center", va="center", fontsize=13, color="0.75" if dark else "0.3")
    arrow(ax, (0.40, 0.08), (0.385, 0.08), color="0.7" if dark else "0.35"); arrow(ax, (0.60, 0.08), (0.615, 0.08), color="0.7" if dark else "0.35")

def draw_observed_expected(ax, gof, state):
    """Observed and model-expected prevalence of one state over age.  gof: columns t_days, state, observed_pct, expected_pct."""
    g = gof[gof.state == state].sort_values("t_days"); x = g.t_days / 30.44; c = S[state]; oc = ps.complement(c)
    ax.plot(x, g.expected_pct, color=c, lw=2.4, marker="o", ms=5, mfc="white", mec=c, mew=1.4, label="Model", zorder=3)
    ax.plot(x, g.observed_pct, ls="none", marker="o", ms=9.5, mfc=oc, mec=ps.darken(oc), mew=1.7, label="Observed", zorder=4)
    ax.set_xticks([0, 6, 12, 18, 24]); ax.set_xlabel("Age (months)"); ax.set_ylabel("Prevalence (%)"); legend_in(ax)

def draw_occupancy(ax, occ, state, variable=None):
    """Probability of one state over age.  occ: columns age_months, state, probability and, for group curves, variable, level."""
    d = occ[occ.state == state]
    if variable is None: ax.plot(d.age_months, d.probability * 100, color=S[state], lw=2.4, label=SN[state])
    else:
        lc = level_colors(variable)
        for lv in level_order(variable):
            dd = d[(d.variable == variable) & (d.level == lv)].sort_values("age_months")
            if len(dd): ax.plot(dd.age_months, dd.probability * 100, color=lc[lv], lw=2.4, marker="o", ms=8, markevery=6, mec="white", mew=1.1, label=level_name(variable, lv))
    ax.set_xticks([0, 6, 12, 18, 24]); ax.set_xlabel("Age (months)"); ax.set_ylabel("Probability (%)"); legend_in(ax)

def draw_months_undernourished(ax, eud, variables=("birth_category", "maternal_education", "site", "sex", "season")):
    """Expected months undernourished by child characteristic.  eud: columns profile_id, variable, level, months_undernourished, lower95, upper95."""
    rows = []
    for var in variables:
        lc = level_colors(var)
        for lv in level_order(var):
            r = eud[(eud.variable == var) & (eud.level == lv)]
            if len(r): rows.append((f"{var_name(var)}: {level_name(var, lv)}", float(r.months_undernourished.iloc[0]), lc[lv], (r.lower95.iloc[0], r.upper95.iloc[0]) if pd.notna(r.lower95.iloc[0]) else None))
    mean_v = float(eud[eud.profile_id == "mean"].months_undernourished.iloc[0]); y = np.arange(len(rows))[::-1]; first = True
    ax.axvline(mean_v, color=ps.BASE_COLOR, ls="--", lw=1.6, zorder=1, label=f"All children, {mean_v:.1f} months")
    for yi, (lab, v, c, ci) in zip(y, rows):
        if ci: ax.plot([ci[0], ci[1]], [yi, yi], color=c, lw=2.0, solid_capstyle="round", zorder=2, label="95% bootstrap interval" if first else None)
        ax.plot(v, yi, "o", ms=11, color=c, mec=ps.darken(c), zorder=3, label="Expected months (point estimate)" if first else None); first = False
        ax.text(v, yi + 0.33, f"{v:.1f}", ha="center", va="bottom", fontsize=12, color="0.1", fontweight="semibold")
    ax.set_yticks(y); ax.set_yticklabels([r[0] for r in rows], fontsize=TS); ax.set_xlim(0, 18); ax.set_ylim(-0.7, len(rows) - 0.3)
    ax.set_xlabel("Expected months undernourished, birth to 24 months"); ax.set_ylabel("Child characteristic"); legend_in(ax, loc="lower right")

def draw_hazard_ratios(ax, hr, a, b, intervals=None):
    """Hazard ratios of every covariate contrast on the transition a -> b.  hr: output of hazard_ratios() (R).
    intervals: bootstrap table with columns quantity ('HR_<variable>=<level>'), from, to, L95, U95."""
    m = hr[hr.variable != "age_band"].copy()
    def lab(v, l, r):
        if v == "sex": return "Sex: female vs male"
        nm = {"site": "Site", "maternal_education": "Education", "season": "Season", "birth_category": "Birth"}[v]
        return f"{nm}: {level_name(v, l)} vs {level_name(v, r)}".replace(" season", "")
    m["label"] = [lab(v, l, r) for v, l, r in zip(m.variable, m.level, m.reference)]; order = list(dict.fromkeys(m.label))
    d = m[(m["from"] == a) & (m.to == b)].set_index("label").reindex(order); y = np.arange(len(order))[::-1]; c = ps.MODEL_COLORS["Constant rates"]; first = True
    for yi, (lbl, r) in zip(y, d.iterrows()):
        if pd.isna(r.hazard_ratio) or not bool(r.reportable): ax.text(1.0, yi, "not estimable", ha="center", va="center", fontsize=11, color="0.5"); continue
        e = r.hazard_ratio; hi = e
        if intervals is not None:
            rr = intervals[(intervals.quantity == f"HR_{r.variable}={r.level}") & (intervals["from"] == a) & (intervals.to == b)]
            if len(rr): hi = min(rr.U95.values[0], 11.5); ax.plot([max(rr.L95.values[0], 0.085), hi], [yi, yi], color=c, lw=1.8, solid_capstyle="round", zorder=2, label="95% bootstrap interval" if first else None)
        ax.plot(e, yi, "o", ms=9, color=c, mec=ps.darken(c), zorder=3, label="Hazard ratio (point estimate)" if first else None); first = False
        ax.text(min(hi, 11.5) * 1.18, yi, f"{e:.2f}", ha="left", va="center", fontsize=12, color="0.1", fontweight="semibold", bbox=dict(fc="white", ec="none", pad=0.6))
    ax.axvline(1.0, color="0.2", ls="--", lw=1.3); ax.set_xscale("log"); ax.set_xlim(0.08, 40); ax.set_xticks([0.1, 0.25, 0.5, 1, 2, 4, 10]); ax.set_xticklabels(["0.1", "0.25", "0.5", "1", "2", "4", "10"]); ax.minorticks_off()
    ax.set_ylim(-3.2, len(order) - 0.3); ax.set_yticks(y); ax.set_yticklabels(order, fontsize=TS); ax.set_xlabel("Hazard ratio (log scale)"); ax.set_ylabel("Covariate contrast"); ax.grid(False); legend_in(ax, loc="lower left")

# =============================================================================== paper figures (fixed recipes)
MAIN_ID = "pooled__constant__site-sex-edu-season-birth"
def _intervals():
    ci = shipped("published", "bootstrap", "main_model_intervals.csv"); ci["quantity"] = ci.quantity.str.replace(r"^HR_(site|maternal_education|season|birth_category)", lambda m: "HR_" + m.group(1) + "=", regex=True).str.replace(r"^HR_sex$", "HR_sex=female", regex=True); return ci

def fig2_state_diagram():
    fig = plt.figure(figsize=(13, 13)); ax = fig.add_axes([0, 0, 1, 1]); tr = table("transition_rates_per_month"); tr = tr[tr.model == "main"]
    draw_state_diagram(ax, tr); return save(fig, "Fig2_state_diagram")

def fig3_observed_vs_model():
    gof = shipped("published", "goodness_of_fit", "prevalence_observed_expected.csv"); gof = gof[gof.model_id == MAIN_ID]
    G = Grid(3, 3, figsize=(15, 14), margin=0.1, pad=0.14, border=False)
    for i, row in enumerate([["N", "U", "S"], ["W", "US", "UW"], ["USW", "D", "L"]]):
        for j, s in enumerate(row): ax = G.axes[i][j]; draw_observed_expected(ax, gof, s); style_axes(ax, grid=False); ax.set_title(SN[s], fontsize=TTL - 1, fontweight="bold", pad=8)
    G.finalize(); return save(G.fig, "Fig3_observed_vs_model_prevalence")

def fig5_months_undernourished():
    G = Grid(1, 1, figsize=(12, 8.5), margin=0.02, pad=0.05, border=False); ax = G.axes[0][0]; draw_months_undernourished(ax, table("months_undernourished_by_profile")); style_axes(ax)
    ax.grid(True, axis="x", color="#e4e4e4", alpha=1.0, lw=0.6); ax.grid(False, axis="y"); G.finalize(); return save(G.fig, "Fig5_expected_time_undernourished")

def fig6_hazard_ratios():
    hr = table("hazard_ratios_main_model"); ci = _intervals(); trans = [("N", "S"), ("S", "N"), ("S", "US"), ("N", "W")]
    G = Grid(2, 2, figsize=(18, 10.5), margin=0.1, pad=0.1)
    for k, (a, b) in enumerate(trans):
        ax = G.axes[k // 2][k % 2]; draw_hazard_ratios(ax, hr, a, b, ci); ax.set_title(f"{SN[a]} to {SN[b].lower()}", fontsize=TTL, fontweight="bold", pad=8); style_axes(ax, grid=False)
    G.finalize(); return save(G.fig, "Fig6_hazard_ratios_2x2")

def figS3_2_occupancy_by_group():
    occ = table("occupancy_by_profile"); covs = ["site", "birth_category", "maternal_education"]; states = ["N", "S", "US", "USW"]
    G = Grid(4, 3, col_titles=[var_name(c) for c in covs], row_titles=[SN[s] if s != "USW" else "Underweight, stunted\nand wasted" for s in states], figsize=(15, 17), margin=0.1, pad=0.14, strip_w=0.7)
    for i, s in enumerate(states):
        for j, c in enumerate(covs): draw_occupancy(G.axes[i][j], occ, s, c); style_axes(G.axes[i][j])
    G.finalize(); return save(G.fig, "FigS3-2_occupancy_by_group")

def readme_diagrams():
    """Light and dark versions of the model diagram for the README."""
    tr = table("transition_rates_per_month"); tr = tr[tr.model == "main"]; out = os.path.join(REPO, "docs", "img"); os.makedirs(out, exist_ok=True)
    for dark in (False, True):
        fig = plt.figure(figsize=(13, 13)); ax = fig.add_axes([0, 0, 1, 1]); draw_state_diagram(ax, tr, dark=dark)
        fig.savefig(os.path.join(out, "model_dark.png" if dark else "model_light.png"), dpi=110, facecolor="#0d1117" if dark else "white"); plt.close(fig)
    return out

ALL = dict(readme=readme_diagrams, fig2=fig2_state_diagram, fig3=fig3_observed_vs_model, fig5=fig5_months_undernourished, fig6=fig6_hazard_ratios, figS3_2=figS3_2_occupancy_by_group)
if __name__ == "__main__":
    todo = []
    for a in sys.argv[1:]:
        if a.startswith("--tables="): OPT["tables"] = a.split("=", 1)[1]
        elif a.startswith("--out="): OPT["out"] = a.split("=", 1)[1]
        elif a == "--transparent": OPT["transparent"] = True
        else: todo.append(a)
    for k in todo or list(ALL): print("ok", k, ALL[k]())

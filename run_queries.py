"""Run every query in sql/queries against data/retail.db, save the results and draw the charts.

Run:  python run_queries.py   (after build_db.py)
Writes results/*.csv, results/charts/*.png and RESULTS.md.
"""
import sqlite3
import time
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import pandas as pd

DB = Path("data/retail.db")
OUT = Path("results")
CHARTS = OUT / "charts"
# Ali Khan's "ink and signal" palette (as on alikhan-1301.github.io)
PAPER, INK, MUTED, LINE = "#f7f6f2", "#121212", "#66655f", "#dcdad2"
ORANGE, BLUE, GREY = "#ff4f00", INK, "#b3b0a6"  # signal for the series that matters, ink for the comparison, dot grey for the rest
SIGNAL_MAP = matplotlib.colors.LinearSegmentedColormap.from_list("signal", [PAPER, ORANGE])
INK_MAP = matplotlib.colors.LinearSegmentedColormap.from_list("ink", [PAPER, INK])


def header(sql, key):
    line = next((l for l in sql.splitlines() if l.startswith(f"-- {key}:")), "")
    return line.split(":", 1)[1].strip()


def run_all(con):
    results = {}
    for path in sorted(Path("sql/queries").glob("*.sql")):
        sql = path.read_text(encoding="utf-8")
        start = time.perf_counter()
        df = pd.read_sql(sql, con)
        results[path.stem] = dict(df=df, question=header(sql, "Question"), techniques=header(sql, "Techniques"),
                                  seconds=time.perf_counter() - start)
        df.to_csv(OUT / f"{path.stem}.csv", index=False)
        print(f"{path.stem}: {len(df)} rows in {results[path.stem]['seconds']:.1f}s")
    return results


def check(con, r):
    """Sanity checks that fail loudly if a query or the cleaning drifts."""
    total = con.execute("SELECT SUM(line_total) FROM invoice_lines").fetchone()[0]
    assert abs(r["01_monthly_revenue_growth"]["df"]["revenue"].sum() - total) < 1, "monthly revenue must add up to total sales"
    cohort = r["03_cohort_retention"]["df"]
    assert (cohort.loc[cohort.months_since == 0, "retention_pct"] == 100).all(), "every cohort starts at 100%"
    rfm = r["06_rfm_segments"]["df"]
    assert rfm["customers"].sum() == con.execute("SELECT COUNT(DISTINCT customer_id) FROM sales").fetchone()[0]
    assert abs(rfm["revenue_share_pct"].sum() - 100) < 0.5
    pareto = r["05_pareto_customers"]["df"]
    assert pareto["revenue_share_pct"].is_monotonic_increasing


def charts(r):
    CHARTS.mkdir(parents=True, exist_ok=True)
    plt.rcParams.update({"axes.spines.top": False, "axes.spines.right": False, "font.size": 10, "figure.facecolor": PAPER, "axes.facecolor": PAPER,
                         "savefig.facecolor": PAPER, "text.color": INK, "axes.labelcolor": MUTED, "xtick.color": MUTED, "ytick.color": MUTED, "axes.edgecolor": LINE})

    m = r["01_monthly_revenue_growth"]["df"]
    m = m[m.is_partial_month == 0]
    fig, ax = plt.subplots(figsize=(10, 4))
    ax.bar(m.month, m.revenue / 1e6, color=[ORANGE if x.endswith("11") else BLUE for x in m.month])
    ax.set_ylabel("Revenue (£ millions)")
    ax.set_title("Monthly revenue, Dec 2009 to Nov 2011 (November in orange: the peak every year)", loc="left")
    ax.tick_params(axis="x", rotation=90)
    fig.tight_layout(); fig.savefig(CHARTS / "monthly_revenue.png", dpi=150); plt.close(fig)

    c = r["03_cohort_retention"]["df"].pivot(index="cohort", columns="months_since", values="retention_pct")
    c = c.drop(columns=0).iloc[:13]
    fig, ax = plt.subplots(figsize=(10, 5.5))
    im = ax.imshow(c.values, cmap=SIGNAL_MAP, vmin=0, vmax=40, aspect="auto")
    ax.set_xticks(range(len(c.columns)), c.columns); ax.set_yticks(range(len(c.index)), c.index)
    for i in range(c.shape[0]):
        for j in range(c.shape[1]):
            if pd.notna(c.iat[i, j]):
                ax.text(j, i, f"{c.iat[i, j]:.0f}", ha="center", va="center", fontsize=8, color="white" if c.iat[i, j] > 25 else "black")
    ax.set_xlabel("Months after first purchase"); ax.set_ylabel("First-purchase month")
    ax.set_title("Cohort retention: % of each cohort buying again", loc="left")
    fig.colorbar(im, ax=ax, label="%")
    fig.tight_layout(); fig.savefig(CHARTS / "cohort_retention.png", dpi=150); plt.close(fig)

    s = r["06_rfm_segments"]["df"]
    fig, ax = plt.subplots(figsize=(9, 3.8))
    y = range(len(s))
    ax.barh([i + .2 for i in y], s.customer_share_pct, height=.4, color=GREY, label="share of customers")
    ax.barh([i - .2 for i in y], s.revenue_share_pct, height=.4, color=ORANGE, label="share of revenue")
    ax.set_yticks(list(y), s.segment); ax.invert_yaxis(); ax.set_xlabel("%"); ax.legend(frameon=False)
    ax.set_title("RFM segments: who brings the revenue", loc="left")
    fig.tight_layout(); fig.savefig(CHARTS / "rfm_segments.png", dpi=150); plt.close(fig)

    h = r["10_weekday_hour"]["df"].set_index("hour")[["mon", "tue", "wed", "thu", "fri", "sat", "sun"]]
    h = h[h.sum(axis=1) > 0]
    fig, ax = plt.subplots(figsize=(7, 5))
    ax.imshow(h.values, cmap=INK_MAP, aspect="auto")
    ax.set_xticks(range(7), h.columns.str.title()); ax.set_yticks(range(len(h)), [f"{x:02d}:00" for x in h.index])
    ax.set_title("Orders by weekday and hour", loc="left")
    fig.tight_layout(); fig.savefig(CHARTS / "weekday_hour.png", dpi=150); plt.close(fig)


def markdown(r, log):
    out = ["# Query results", "", "Generated by `run_queries.py`. Each section is one file in `sql/queries`.", "",
           "## Cleaning log", "", log.to_markdown(index=False), ""]
    for name, q in r.items():
        out += [f"## {name}", "", f"**Question:** {q['question']}", "", f"**SQL techniques:** {q['techniques']}", "",
                q["df"].head(15).to_markdown(index=False), ""]
        if len(q["df"]) > 15:
            out += [f"_First 15 of {len(q['df'])} rows; the rest is in `results/{name}.csv`._", ""]
    Path("RESULTS.md").write_text("\n".join(out), encoding="utf-8")


def main():
    OUT.mkdir(exist_ok=True)
    con = sqlite3.connect(DB)
    r = run_all(con)
    check(con, r)
    charts(r)
    markdown(r, pd.read_sql("SELECT * FROM cleaning_log ORDER BY step, rule", con))
    con.close()
    print("checks passed; wrote results/, results/charts/ and RESULTS.md")


if __name__ == "__main__":
    main()

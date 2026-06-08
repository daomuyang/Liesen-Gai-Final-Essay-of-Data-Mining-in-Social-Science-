"""
graph.py | 读取 main.do 导出的 coef_export.csv，绘制图3-图5
运行顺序：data.do -> main.do -> graph.py
"""
import csv
import os
import numpy as np
import matplotlib.pyplot as plt

ROOT = r"/Users/gailiesen/Documents/学/大三下/社会科学数据挖掘/期末论文"
OUTPUT = os.path.join(ROOT, "回归结果")
COEF_PATH = os.path.join(OUTPUT, "coef_export.csv")

plt.rcParams["font.sans-serif"] = ["PingFang SC", "Arial Unicode MS", "SimHei"]
plt.rcParams["axes.unicode_minus"] = False

NAME_MAP = {
    "基准_劳动参与": "劳动参与",
    "基准_工作时长": "周工作时长",
    "基准_收入对数": "年收入对数",
    "基准_非正规就业": "非正规就业",
    "交互项_城镇增量": "城镇额外效应",
    "异质性_rural": "农村",
    "异质性_urban": "城镇",
    "异质性_lowedu": "低学历",
    "异质性_highedu": "高学历",
    "异质性_multi": "多子女",
    "异质性_only": "独生子女",
    "异质性_hi_tutor": "高培训依赖",
    "异质性_lo_tutor": "低培训依赖",
    "异质性_primary": "小学",
    "异质性_middle": "初中",
    "机制_辅导时长": "辅导时长",
    "机制_培训支出": "校外培训支出",
    "机制_课后服务": "课后服务",
    "机制_mom_tutor_hours": "辅导时长",
    "机制_ln_tutor_fee": "校外培训支出",
    "机制_school_service": "课后服务",
    "机制_tutor_class": "学科辅导班",
    "机制_private_tutor": "家教",
    "机制_tutor_any": "任何校外培训",
    "机制_ln_edu_spend": "教育总支出",
    "机制_城镇劳动_控课后": "城镇劳动(控课后)",
}


def read_coef(path):
    rows = []
    with open(path, newline="", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        for row in reader:
            pval_raw = (row.get("pval") or "").strip()
            rows.append({
                "name": NAME_MAP.get(row["name"], row["name"]),
                "coef": float(row["coef"]),
                "se": float(row["se"]) if row.get("se", "").strip() else float("nan"),
                "pval": float(pval_raw) if pval_raw else 1.0,
            })
    return rows


def plot_forest(rows, title, path, order):
    idx = {r["name"]: r for r in rows}
    data = [idx[k] for k in order if k in idx]
    if not data:
        print("跳过空图:", title)
        return
    labels = [d["name"] for d in data]
    coefs = np.array([d["coef"] for d in data])
    ses = np.array([d["se"] for d in data])
    ci = 1.96 * ses
    y = np.arange(len(labels))
    colors = plt.cm.tab10(np.linspace(0, 1, len(labels)))

    fig, ax = plt.subplots(figsize=(10, max(4, 0.45 * len(labels) + 1.5)))
    ax.errorbar(coefs, y, xerr=ci, fmt="none", ecolor="gray", elinewidth=1.8, capsize=4)
    for i, (c, col) in enumerate(zip(coefs, colors)):
        ax.scatter(c, i, color=col, s=80, zorder=5)
    ax.axvline(0, color="red", linestyle="--", linewidth=1.2)
    ax.set_yticks(y)
    ax.set_yticklabels(labels, fontsize=11)
    ax.set_xlabel("DID 系数（与 main.do 一致）", fontsize=12)
    ax.set_title(title, fontsize=14, pad=12)
    ax.grid(axis="x", alpha=0.25)
    plt.tight_layout()
    plt.savefig(path, dpi=300, bbox_inches="tight")
    plt.close()


def main():
    if not os.path.isfile(COEF_PATH):
        raise FileNotFoundError(f"请先运行 do data.do 与 do main.do，生成 {COEF_PATH}")

    rows = read_coef(COEF_PATH)
    os.makedirs(OUTPUT, exist_ok=True)

    base_order = ["劳动参与", "周工作时长", "年收入对数", "非正规就业"]
    # 与表8一致：不含处理组内 post 效应（小学/初中见表10，不纳入本图）
    hetero_order = [
        "农村", "城镇", "低学历", "高学历",
        "多子女", "独生子女", "高培训依赖", "低培训依赖",
    ]
    mech_order = [
        "辅导时长", "校外培训支出", "课后服务",
        "学科辅导班", "家教", "任何校外培训", "教育总支出",
    ]

    plot_forest(rows, "双减对母亲劳动：基准效应", os.path.join(OUTPUT, "图3_基准效应森林图.png"), base_order)
    plot_forest(rows, "双减对母亲劳动：异质性效应", os.path.join(OUTPUT, "图4_异质性效应森林图.png"), hetero_order)
    plot_forest(rows, "双减政策机制检验", os.path.join(OUTPUT, "图5_机制效应森林图.png"), mech_order)

    print("图3-图5 已保存至:", OUTPUT)
    for r in rows:
        sig = "***" if r["pval"] < 0.01 else ("**" if r["pval"] < 0.05 else ("*" if r["pval"] < 0.1 else ""))
        print(f"  {r['name']:12s}  coef={r['coef']:+.4f}  se={r['se']:.4f}  {sig}")


if __name__ == "__main__":
    main()

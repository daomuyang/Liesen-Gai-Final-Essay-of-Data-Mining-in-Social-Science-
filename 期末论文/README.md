# “双减”政策对义务教育阶段学生母亲劳动供给的影响

复旦大学社会科学数据挖掘课程期末论文（盖烈森，23307130013@m.fudan.edu.cn）

## 仓库结构

```
.
├── paper.tex / paper.pdf          # 论文正文与附录
├── data.do                        # CFPS 清洗与描述性统计（表1—3b）
├── main.do                        # DID 回归、稳健性、机制、异质性（表4—10）
├── run_all.do                     # 依次运行 data.do、main.do
├── graph.py                       # 读取 coef_export.csv，生成图3—5
├── 表1_全样本描述性统计.rtf
├── 表2_分年度描述性统计.rtf
├── 表3_政策前平衡性检验.rtf
├── 表3b_年龄可比子样本平衡性.rtf
├── 双减_母亲劳动供给_最终数据.dta
├── 双减_母亲劳动供给_最终数据_全样本含混合家庭.dta  # 稳健性用
├── 回归结果/
│   ├── coef_export.csv
│   ├── 表4—表10、表9b/9c（.rtf）
│   └── 图1—图5（.png）
├── 参考文献/                      # 文献原文与政策文件
└── CFPS2018Stata/ CFPS2020Stata/ CFPS2022Stata/  # 原始问卷（需自行申请）
```

## 环境要求

- Stata 18+
- Python 3（`matplotlib`、`pandas`）
- XeLaTeX（`ctex` 宏包）编译论文
- CFPS 2018/2020/2022 原始数据（向北京大学中国社会科学调查中心申请）

## 复现步骤

在仓库根目录：

```stata
do data.do
do main.do
```

或：

```stata
do run_all.do
```

然后：

```bash
python3 graph.py
xelatex paper.tex
xelatex paper.tex
```

若已存在 `双减_母亲劳动供给_最终数据.dta`，可跳过 `data.do`，直接运行 `main.do` 与 `graph.py`。

## 说明

- 图1—2 由 `main.do` 生成；图3—5 由 `graph.py` 生成。
- 图4 仅含表8 八个分样本 DID，不含处理组内小学/初中 post 效应。

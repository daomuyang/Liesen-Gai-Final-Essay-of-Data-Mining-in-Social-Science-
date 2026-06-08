* 一键运行：data -> main（图3-5 需再执行 python3 graph.py）
* 请在仓库根目录启动 Stata 后执行本文件
global root "`c(pwd)'"
cd "`root'"
do data.do
do main.do
disp "请在终端执行: python3 graph.py  以生成图3-5"
disp "论文编译: xelatex paper.tex（建议连续两遍）"

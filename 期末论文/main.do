* ==============================================
* 双减政策对母亲劳动供给 | DID回归（依赖 data.do）
* ==============================================
clear all
set more off
set maxvar 12000
version 18
eststo clear
set seed 12345

global root "/Users/gailiesen/Documents/学/大三下/社会科学数据挖掘/期末论文"
global output "$root/回归结果"
cap mkdir "$output"

global controls "mom_age mom_age_sq mom_edu marriage urban family_size ln_finc child_age child_gender mom_health dad_edu"

capture program drop load_analysis
program define load_analysis
    args dtafile
    if "`dtafile'" == "" local dtafile "双减_母亲劳动供给_最终数据.dta"
    use "$root/`dtafile'", clear
    winsor2 work_hours ln_income ln_finc mom_age child_age mom_tutor_hours tutor_fee wd5total, cuts(1 99) replace
end

capture program drop export_margin
program define export_margin
    args name dep vname
    scalar __coef = _b[`vname']
    scalar __se   = _se[`vname']
    scalar __pval = 2*ttail(e(N)-1, abs(__coef/__se))
    scalar __n    = e(N)
    tempname pf
    postfile `pf' str32 name str16 depvar double coef se pval N using "$output/_coef_append.dta", replace
    post `pf' ("`name'") ("`dep'") (__coef) (__se) (__pval) (__n)
    postclose `pf'
    preserve
        use "$output/coef_export.dta", clear
        append using "$output/_coef_append.dta"
        save "$output/coef_export.dta", replace
    restore
    erase "$output/_coef_append.dta"
    scalar drop __coef __se __pval __n
end

* 导出 DID 系数供 graph.py 读取
capture program drop export_did
program define export_did
    args name ymodel
    scalar __coef = _b[did]
    scalar __se   = _se[did]
    scalar __pval = 2*ttail(e(N)-1, abs(__coef/__se))
    scalar __n    = e(N)
    tempname pf
    postfile `pf' str32 name str16 depvar double coef se pval N using "$output/coef_export.dta", replace
    post `pf' ("`name'") ("`ymodel'") (__coef) (__se) (__pval) (__n)
    postclose `pf'
    scalar drop __coef __se __pval __n
end

capture program drop append_did
program define append_did
    args name ymodel
    scalar __coef = _b[did]
    scalar __se   = _se[did]
    scalar __pval = 2*ttail(e(N)-1, abs(__coef/__se))
    scalar __n    = e(N)
    tempname pf
    postfile `pf' str32 name str16 depvar double coef se pval N using "$output/_coef_append.dta", replace
    post `pf' ("`name'") ("`ymodel'") (__coef) (__se) (__pval) (__n)
    postclose `pf'
    scalar drop __coef __se __pval __n
    preserve
        use "$output/coef_export.dta", clear
        append using "$output/_coef_append.dta"
        save "$output/coef_export.dta", replace
    restore
    erase "$output/_coef_append.dta"
end

* ==================================================================
* 一、基准回归
* ==================================================================
disp "========== 1. 基准DID =========="
load_analysis

label var labor_part "母亲劳动参与"
label var work_hours "母亲周工作时长"
label var ln_income "母亲年收入对数"
label var informal "母亲非正规就业"
label var did "DID交互项"

* 1.1 劳动参与：Probit + 平均边际效应（主规格）
probit labor_part treat post did, vce(cluster provcd)
margins, dydx(*) post
eststo base1_1: estimates store base1_1

probit labor_part treat post did $controls, vce(cluster provcd)
margins, dydx(*) post
eststo base1_2: estimates store base1_2

probit labor_part treat post did $controls i.provcd i.cyear, vce(cluster provcd)
margins, dydx(*) post
eststo base1_3: estimates store base1_3
local real_did = _b[did]
export_did "基准_劳动参与" "labor_part"

* 1.2 城乡交互（核心发现：城镇效应）
gen did_urban = did * urban
probit labor_part treat post did did_urban $controls i.provcd i.cyear, vce(cluster provcd)
margins, dydx(did did_urban) post
eststo interact: estimates store interact
scalar __b = _b[did_urban]
scalar __s = _se[did_urban]
scalar __p = 2*ttail(e(N)-1, abs(__b/__s))
tempname pf
postfile `pf' str32 name str16 depvar double coef se pval N using "$output/_coef_append.dta", replace
post `pf' ("交互项_城镇增量") ("did_urban") (__b) (__s) (__p) (e(N))
postclose `pf'
preserve
    use "$output/coef_export.dta", clear
    append using "$output/_coef_append.dta"
    save "$output/coef_export.dta", replace
restore
erase "$output/_coef_append.dta"
scalar drop __b __s __p

* 1.3 周工作时长（就业者）
eststo base2_1: reg work_hours treat post did if labor_part==1, vce(cluster provcd)
eststo base2_2: reg work_hours treat post did $controls if labor_part==1, vce(cluster provcd)
eststo base2_3: reg work_hours treat post did $controls i.provcd i.cyear if labor_part==1, vce(cluster provcd)
append_did "基准_工作时长" "work_hours"

* 1.4 收入与非正规就业
eststo base3_1: reg ln_income treat post did if labor_part==1, vce(cluster provcd)
eststo base3_2: reg ln_income treat post did $controls if labor_part==1, vce(cluster provcd)
eststo base3_3: reg ln_income treat post did $controls i.provcd i.cyear if labor_part==1, vce(cluster provcd)
append_did "基准_收入对数" "ln_income"

probit informal treat post did $controls i.provcd i.cyear if labor_part==1, vce(cluster provcd)
margins, dydx(did) post
eststo base4_3: estimates store base4_3
append_did "基准_非正规就业" "informal"

esttab base1_1 base1_2 base1_3 using "$output/表4_基准回归_劳动参与.rtf", replace ///
    label nogap se star(* 0.1 ** 0.05 *** 0.01) ///
    title("表4 双减政策对母亲劳动参与的影响(Probit边际效应)") ///
    mtitles("无控制" "加控制" "加省份与年份FE") keep(treat post did) ///
    addnotes("样本为母亲-年份、学段一致家庭；标准误聚类到省份。")

esttab interact using "$output/表4b_城乡交互效应.rtf", replace ///
    label nogap se star(* 0.1 ** 0.05 *** 0.01) ///
    title("表4b 城乡异质性：DID与城镇交互项(Probit边际效应)") keep(did did_urban) ///
    coeflabels(did "义务教育×政策后" did_urban "上述效应×城镇") ///
    addnotes("did_urban为城镇母亲的额外政策效应；标准误聚类到省份。")

esttab base2_1 base2_2 base2_3 using "$output/表4c_基准回归_工作时长.rtf", replace ///
    label nogap se star(* 0.1 ** 0.05 *** 0.01) ///
    title("表4c 对有酬就业母亲的周工作时长") keep(treat post did) ///
    addnotes("OLS；限于有酬就业；标准误聚类到省份。")

esttab base3_2 base3_3 base4_3 using "$output/表5_基准回归_收入与就业质量.rtf", replace ///
    label nogap se star(* 0.1 ** 0.05 *** 0.01) ///
    title("表5 收入与就业质量") keep(treat post did) ///
    addnotes("收入为OLS；非正规就业为Probit边际效应；限于有酬就业。")
eststo clear

* ==================================================================
* 二、事件研究
* ==================================================================
disp "========== 2. 事件研究 =========="
load_analysis

gen event_2020 = treat_2020
gen event_2022 = treat_2022

probit labor_part event_2020 event_2022 $controls i.provcd i.cyear, vce(cluster provcd)
margins, dydx(event_2020 event_2022) post
eststo event_study: estimates store event_study

esttab event_study using "$output/表6_事件研究法_平行趋势与动态效应.rtf", replace ///
    label nogap se star(* 0.1 ** 0.05 *** 0.01) ///
    title("表6 动态效应与平行趋势(Probit边际效应)") ///
    keep(event_2020 event_2022) ///
    coeflabels(event_2020 "2020(政策前)" event_2022 "2022(政策后)") ///
    addnotes("以2018为基期；政策前系数不显著则支持平行趋势。")

coefplot event_study, keep(event_2020 event_2022) vertical ///
    coeflabels(event_2020="2020(政策前)" event_2022="2022(政策后)") ///
    yline(0, lcolor(red) lpattern(dash)) ///
    title("双减对母亲劳动参与的动态效应") ytitle("边际效应") ///
    ciopts(lcolor(navy)) msymbol(circle) mcolor(navy)
graph export "$output/图1_事件研究法_平行趋势与动态效应.png", replace
eststo clear

* ==================================================================
* 三、稳健性
* ==================================================================
disp "========== 3. 稳健性 =========="
load_analysis

preserve
    keep if cyear == 2020
    psmatch2 treat mom_age mom_edu marriage ln_finc urban, out(labor_part) neighbor(1) caliper(0.05)
    keep if _weight != .
    estpost ttest labor_part work_hours ln_income ln_finc mom_age mom_edu marriage urban, by(treat)
    esttab using "$output/表7附_PSM匹配后平衡性检验.rtf", replace se label nogap ///
        title("表7附 PSM匹配后平衡性检验")
    keep mom_pid
    duplicates drop mom_pid, force
    tempfile matched
    save `matched'
restore
merge m:1 mom_pid using `matched', keep(match) nogen
probit labor_part treat post did $controls i.provcd i.cyear, vce(cluster provcd)
margins, dydx(did) post
eststo psm_did: estimates store psm_did
load_analysis

load_analysis
probit labor_part treat post did $controls i.provcd if inlist(cyear,2018,2022), vce(cluster provcd)
margins, dydx(did) post
eststo twoperiod: estimates store twoperiod

preserve
    keep if n_year == 3
    xtset mom_pid cyear
    probit labor_part treat post did $controls i.cyear, vce(cluster mom_pid)
    margins, dydx(did) post
    eststo balance_panel: estimates store balance_panel
restore

load_analysis "双减_母亲劳动供给_最终数据_全样本含混合家庭.dta"
probit labor_part treat post did $controls i.provcd i.cyear, vce(cluster provcd)
margins, dydx(did) post
eststo full_mixed: estimates store full_mixed

load_analysis
gen did_urban = did * urban
probit labor_part treat post did did_urban $controls i.provcd i.cyear, vce(cluster provcd)
margins, dydx(did did_urban) post
eststo interact_rob: estimates store interact_rob

* 年龄可比子样本（回应学前vs义务教育生命周期差异）
probit labor_part treat post did $controls i.provcd i.cyear if sample_age_comp==1, vce(cluster provcd)
margins, dydx(did) post
eststo age_comp: estimates store age_comp
append_did "稳健_年龄可比" "labor_part"

* 政策前差异化趋势：treat×线性时间
probit labor_part treat post did treat_trend $controls i.provcd i.cyear, vce(cluster provcd)
margins, dydx(did treat_trend) post
eststo flex_trend: estimates store flex_trend
export_margin "稳健_趋势项" "labor_part" "treat_trend"

matrix placebo = J(500, 1, .)
forvalues i = 1/500 {
    cap drop random_treat random_did
    gen random_treat = runiform() < 0.67
    gen random_did = random_treat * post
    quietly probit labor_part random_treat post random_did $controls i.provcd i.cyear, vce(cluster provcd)
    matrix placebo[`i', 1] = _b[random_did]
}
svmat placebo
twoway (kdensity placebo1, lcolor(navy) lwidth(medthick)), ///
    title("安慰剂检验：随机处理组") ///
    xline(`real_did', lcolor(red) lpattern(dash)) ///
    ytitle("密度") xtitle("随机DID系数") legend(off)
graph export "$output/图2_安慰剂检验.png", replace
drop placebo1

esttab psm_did twoperiod balance_panel full_mixed interact_rob age_comp flex_trend ///
    using "$output/表7_稳健性检验.rtf", replace ///
    label nogap se star(* 0.1 ** 0.05 *** 0.01) ///
    title("表7 稳健性检验(Probit边际效应)") ///
    mtitles("PSM-DID" "2018/2022" "平衡面板" "含混合家庭" "城乡交互" "年龄可比" "灵活趋势") ///
    keep(did did_urban treat_trend) ///
    coeflabels(did "DID" did_urban "DID×城镇" treat_trend "处理组×时间趋势")
eststo clear

* ==================================================================
* 四、异质性（分样本 Probit）
* ==================================================================
disp "========== 4. 异质性 =========="
load_analysis

foreach g in rural urban lowedu highedu multi only hi_tutor lo_tutor {
    if "`g'"=="rural" local cond "urban==0"
    if "`g'"=="urban" local cond "urban==1"
    if "`g'"=="lowedu" local cond "mom_edu<3 & !missing(mom_edu)"
    if "`g'"=="highedu" local cond "mom_edu>=3 & !missing(mom_edu)"
    if "`g'"=="multi" local cond "n_children>1"
    if "`g'"=="only" local cond "n_children==1"
    if "`g'"=="hi_tutor" local cond "high_tutor_pre==1"
    if "`g'"=="lo_tutor" local cond "high_tutor_pre==0"
    quietly count if (`cond')
    if r(N) < 400 continue
    local nsub = r(N)
    * 处理组子样本内 treat 恒定，仅保留 post 与 did
    local xlist "treat post did"
    quietly count if (`cond') & treat==1
    if r(N) == `nsub' local xlist "post did"
    capture noisily probit labor_part `xlist' $controls i.provcd i.cyear if (`cond'), vce(cluster provcd)
    if _rc continue
    capture noisily margins, dydx(did) post
    if _rc continue
    eststo hetero_`g': estimates store hetero_`g'
    append_did "异质性_`g'" "labor_part"
}

esttab hetero_rural hetero_urban hetero_lowedu hetero_highedu hetero_multi hetero_only ///
    hetero_hi_tutor hetero_lo_tutor ///
    using "$output/表8_异质性分析.rtf", replace label nogap se star(* 0.1 ** 0.05 *** 0.01) ///
    title("表8 异质性分析(Probit DID边际效应)") ///
    mtitles("农村" "城镇" "低学历" "高学历" "多子女" "独生子女" "高培训依赖" "低培训依赖") ///
    keep(did) coeflabels(did "DID效应")

* 处理组内年级：treat 恒定，以 post 识别政策后效应（等价于 did）
foreach g in primary middle {
    if "`g'"=="primary" local cond "treat==1 & wc3==3"
    if "`g'"=="middle" local cond "treat==1 & wc3==4"
    quietly count if (`cond')
    if r(N) < 400 continue
    capture noisily probit labor_part post $controls i.provcd i.cyear if (`cond'), vce(cluster provcd)
    if _rc continue
    capture noisily margins, dydx(post) post
    if _rc continue
    eststo hetero_`g': estimates store hetero_`g'
    tempname pf
    scalar __c = _b[post]
    scalar __s = _se[post]
    scalar __p = 2*ttail(e(N)-1, abs(__c/__s))
    postfile `pf' str32 name str16 depvar double coef se pval N using "$output/_coef_append.dta", replace
    post `pf' ("异质性_`g'") ("labor_part") (__c) (__s) (__p) (e(N))
    postclose `pf'
    preserve
        use "$output/coef_export.dta", clear
        append using "$output/_coef_append.dta"
        save "$output/coef_export.dta", replace
    restore
    erase "$output/_coef_append.dta"
    scalar drop __c __s __p
}

esttab hetero_primary hetero_middle using "$output/表10_分年级异质性检验.rtf", replace ///
    label nogap se star(* 0.1 ** 0.05 *** 0.01) ///
    title("表10 子女年级异质性(处理组内)") mtitles("小学" "初中") keep(post) ///
    coeflabels(post "政策后效应(处理组内)") ///
    addnotes("子样本均为义务教育家庭；treat 恒定故以 post 刻画政策冲击。")
eststo clear

* ==================================================================
* 五、机制（全样本 + 城镇子样本）
* ==================================================================
disp "========== 5. 机制 =========="
load_analysis

foreach m in mom_tutor_hours ln_tutor_fee school_service tutor_class private_tutor tutor_any ln_edu_spend {
    capture confirm variable `m'
    if _rc continue
    capture confirm numeric variable `m'
    if _rc {
        probit `m' treat post did $controls i.provcd i.cyear, vce(cluster provcd)
        margins, dydx(did) post
    }
    else {
        reg `m' treat post did $controls i.provcd i.cyear, vce(cluster provcd)
    }
    eststo mech_`m': estimates store mech_`m'
    append_did "机制_`m'" "`m'"
}

esttab mech_mom_tutor_hours mech_ln_tutor_fee mech_school_service ///
    mech_tutor_class mech_private_tutor mech_tutor_any mech_ln_edu_spend ///
    using "$output/表9_机制分析.rtf", replace ///
    label nogap se star(* 0.1 ** 0.05 *** 0.01) ///
    title("表9 机制检验：政策对教育投入与母亲时间") keep(treat post did) ///
    addnotes("二元机制变量为Probit边际效应；连续变量为OLS。")
eststo clear

* 城镇机制：课后服务能否解释劳动参与上升
load_analysis
preserve
    keep if urban == 1
    reg school_service treat post did $controls i.provcd i.cyear, vce(cluster provcd)
    eststo urb_mech_ss: estimates store urb_mech_ss
    probit labor_part treat post did school_service $controls i.provcd i.cyear, vce(cluster provcd)
    eststo urb_mech_lp: estimates store urb_mech_lp
    margins, dydx(did) post
    append_did "机制_城镇劳动_控课后" "labor_part"
    esttab urb_mech_ss urb_mech_lp using "$output/表9b_城镇机制_课后服务.rtf", replace ///
        label nogap se star(* 0.1 ** 0.05 *** 0.01) ///
        title("表9b 城镇子样本：课后服务与劳动参与") keep(treat post did school_service) ///
        mtitles("课后服务(OLS)" "劳动参与(Probit)") ///
        addnotes("检验校内服务替代机制；标准误聚类到省份。")
    eststo clear
restore

* 低学历调节：did×低学历
load_analysis
gen did_low = did * low_edu
probit labor_part treat post did did_low $controls i.provcd i.cyear, vce(cluster provcd)
margins, dydx(did did_low) post
eststo did_lowedu: estimates store did_lowedu
export_margin "交互_低学历增量" "labor_part" "did_low"
esttab did_lowedu using "$output/表9c_低学历交互.rtf", replace ///
    label nogap se star(* 0.1 ** 0.05 *** 0.01) ///
    title("表9c DID与低学历母亲交互") keep(did did_low) ///
    coeflabels(did "义务教育×政策后" did_low "上述×低学历")
eststo clear

* 导出 CSV 给 Python
use "$output/coef_export.dta", clear
export delimited using "$output/coef_export.csv", replace

disp "========== 回归完成；系数已导出至 coef_export.csv =========="

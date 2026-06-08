* ==============================================
* CFPS数据处理 | 双减政策对母亲劳动供给（DID）
* 变量构造遵循原代码口径；分析单元为母亲-年份
* ==============================================
clear all
set more off
set maxvar 12000
version 18

global root "/Users/gailiesen/Documents/学/大三下/社会科学数据挖掘/期末论文"
global output "$root"
cap mkdir "$output"

local years 2018 2020 2022

* ========== 分年度循环清洗 ==========
foreach year of local years {
    local yy = substr("`year'", 3, 2)
    disp "==================== 开始处理 `year' 年数据 ===================="

    * 1. 家庭成员表 famconf
    use "$root/CFPS`year'Stata/cfps`year'famconf.dta", clear
    rename *, lower

    if `year' == 2020 {
        keep fid`yy' tb4_a`yy'_m tb4_a`yy'_f familysize`yy' fid_provcd`yy' fid_urban`yy' hukou_a`yy'_m pid_a_m
        rename pid_a_m pid_m
    }
    else {
        keep fid`yy' tb4_a`yy'_m tb4_a`yy'_f familysize`yy' fid_provcd`yy' fid_urban`yy' hukou_a`yy'_m pid_m
    }

    duplicates drop fid`yy', force
    tempfile fam_`year'
    save `fam_`year''

    * 2. 家庭经济表 famecon
    use "$root/CFPS`year'Stata/cfps`year'famecon.dta", clear
    rename *, lower
    keep fid`yy' finc
    replace finc = . if finc < 0
    gen ln_finc = ln(finc + 1) if !missing(finc)
    duplicates drop fid`yy', force

    merge 1:1 fid`yy' using `fam_`year'', keep(match) nogen
    tempfile fam_econ_`year'
    save `fam_econ_`year''

    * 3. 个人问卷 person（母亲劳动、收入、健康；学历备用）
    use "$root/CFPS`year'Stata/cfps`year'person.dta", clear
    rename *, lower
    rename pid mom_pid

    keep mom_pid fid`yy' gender age qp201 employ qg1 qg5 qg6 emp_income qea0
    capture confirm variable cfps`year'edu
    if !_rc keep mom_pid fid`yy' gender age qp201 employ qg1 qg5 qg6 emp_income qea0 cfps`year'edu

    keep if gender == 0 & inrange(age, 18, 55)

    foreach var of varlist employ qg1 qg5 qg6 emp_income qp201 age qea0 {
        replace `var' = . if `var' < 0
    }
    capture confirm variable cfps`year'edu
    if !_rc replace cfps`year'edu = . if cfps`year'edu < 0

    * 婚姻（qea0：1未婚 2在婚 3同居 4离婚 5丧偶）
    gen marriage = .
    replace marriage = 1 if inlist(qea0, 2, 3)
    replace marriage = 0 if inlist(qea0, 1, 4, 5)

    capture confirm variable cfps`year'edu
    if !_rc rename cfps`year'edu mom_edu_p
    else gen mom_edu_p = .

    * 劳动参与（与原定义一致）
    gen labor_part = .
    replace labor_part = 1 if employ == 1
    replace labor_part = 0 if inlist(employ, 0, 2, 3, 9)

    * 周工作时长；年收入对数（emp_income为过去12个月个人收入）
    gen work_hours = qg6 if employ == 1
    gen ln_income = ln(emp_income + 1) if !missing(emp_income) & emp_income > 0

    * 非正规就业（与原定义一致）
    gen informal = .
    replace informal = 1 if qg5 == 0 & inlist(qg1, 1, 5)
    replace informal = 0 if qg5 == 1

    rename age mom_age
    rename qp201 mom_health

    duplicates drop mom_pid, force
    tempfile mom_`year'
    save `mom_`year''

    * 4. 少儿代答问卷 childproxy
    use "$root/CFPS`year'Stata/cfps`year'childproxy.dta", clear
    rename *, lower
    rename pid child_pid

    if `year' == 2018 {
        keep child_pid fid`yy' wc3_b_2 wd503r wd5total wt1 wt8 wf4_s_* wf401_s_*hour wt2 wt201 gender wc5_b_2 age
        rename wc3_b_2 wc3
        rename wc5_b_2 wc5
    }
    else {
        keep child_pid fid`yy' wc3 wd503r wd5total wt1 wt8 wf4_s_* wf401_s_*hour wt2 wt201 gender wc5 age
    }

    foreach var of varlist wc3 wd503r wd5total wt1 wt8 wf4_s_* wf401_s_*hour wt2 wt201 wc5 age {
        replace `var' = . if `var' < 0
    }

    * wc3：1托儿所 2幼儿园 3小学 4初中；处理组=义务教育（不含高中/大学）
    gen treat = inlist(wc3, 3, 4) if !missing(wc3)

    * 机制：校外培训参与（孟涓涓等）、教育总支出
    gen tutor_class = (wt1 == 1) if !missing(wt1)
    gen private_tutor = (wt8 == 1) if !missing(wt8)
    gen tutor_any = (tutor_class == 1 | private_tutor == 1) ///
        if !missing(tutor_class) | !missing(private_tutor)

    rename wd503r tutor_fee
    rename age child_age
    rename gender child_gender
    rename wc5 child_grade
    rename wt2 school_service
    rename wt201 school_service_hours

    duplicates drop child_pid fid`yy', force
    tempfile child_`year'
    save `child_`year''

    * 5. 家庭-子女
    use `fam_econ_`year'', clear
    merge 1:m fid`yy' using `child_`year'', keep(match) nogen
    tempfile fam_child_`year'
    save `fam_child_`year''

    * 6. 母亲匹配
    use `mom_`year'', clear
    merge m:m fid`yy' using `fam_child_`year'', keep(match) nogen

    gen mom_tutor_hours = .
    forvalues i = 1/5 {
        replace mom_tutor_hours = wf401_s_`i'hour if wf4_s_`i' == mom_pid
    }

    rename fid`yy' fid
    rename tb4_a`yy'_m mom_edu
    rename tb4_a`yy'_f dad_edu
    replace mom_edu = mom_edu_p if (missing(mom_edu) | mom_edu < 0) & !missing(mom_edu_p)
    drop mom_edu_p
    rename familysize`yy' family_size
    rename fid_provcd`yy' provcd_year
    rename fid_urban`yy' urban
    rename hukou_a`yy'_m hukou

    foreach var of varlist mom_edu dad_edu urban hukou {
        replace `var' = . if `var' < 0
    }

    gen cyear = `year'
    tempfile raw_`year'
    save `raw_`year''
}

* ========== 拼接 ==========
use `raw_2018', clear
append using `raw_2020', nolabel
append using `raw_2022', nolabel

label drop _all

* 省份不变性
bysort mom_pid (cyear): gen provcd = provcd_year[1]
bysort mom_pid provcd: gen tag = (_n == 1)
bysort mom_pid: egen n_prov = total(tag)
assert n_prov == 1
drop n_prov tag provcd_year

gen mom_age_sq = mom_age^2

* 仅保留学前+义务教育子女（wc3 1-4）
keep if inrange(wc3, 1, 4)

* 家庭内学段一致性：剔除同一母亲-年份既有学前又有义务教育的观测
bysort mom_pid cyear: egen wc3_min = min(wc3)
bysort mom_pid cyear: egen wc3_max = max(wc3)
gen fam_mixed = (wc3_min <= 2 & wc3_max >= 3)
gen sample_clean = (fam_mixed == 0)

* 家庭层面处理组（任一子女处于义务教育）
bysort mom_pid cyear: egen treat_fam = max(treat)
bysort mom_pid cyear: egen n_children = count(child_pid)

* 子女年龄可比：处理组6-16岁、对照组3-6岁（缓解学前vs义务教育生命周期差）
gen sample_age_comp = (treat_fam == 1 & inrange(child_age, 6, 16)) ///
    | (treat_fam == 0 & inrange(child_age, 3, 6))

* 母亲学历分组（黄斌等：低学历家庭校外依赖更强）
gen low_edu = (mom_edu < 3) if !missing(mom_edu)
gen high_edu = (mom_edu >= 3) if !missing(mom_edu)

* 汇总至母亲-年份
collapse (first) labor_part work_hours ln_income informal mom_age mom_age_sq ///
         mom_edu mom_health marriage urban hukou family_size ln_finc dad_edu ///
         fid provcd sample_clean fam_mixed n_children sample_age_comp low_edu high_edu ///
         (max) treat treat_fam wc3 school_service school_service_hours ///
         tutor_class private_tutor tutor_any ///
         child_age child_gender child_grade ///
         (first) mom_tutor_hours (sum) tutor_fee wd5total, ///
         by(mom_pid cyear)

replace treat = treat_fam
drop treat_fam

gen post = (cyear == 2022)
gen did = treat * post
gen ln_tutor_fee = ln(tutor_fee + 1) if tutor_fee > 0
gen ln_edu_spend = ln(wd5total + 1) if wd5total > 0
gen trend = cyear - 2018
gen treat_trend = treat * trend

gen treat_2018 = treat * (cyear == 2018)
gen treat_2020 = treat * (cyear == 2020)
gen treat_2022 = treat * (cyear == 2022)

* 政策前(2020)高培训家庭：检验“校外依赖”调节效应
preserve
    keep if cyear == 2020
    egen p50_fee = pctile(tutor_fee), p(50)
    gen high_tutor_pre = (tutor_fee >= p50 & tutor_fee > 0) if !missing(tutor_fee)
    replace high_tutor_pre = 0 if missing(high_tutor_pre)
    keep mom_pid high_tutor_pre
    duplicates drop mom_pid, force
    tempfile ht
    save `ht'
restore
merge m:1 mom_pid using `ht', nogen
replace high_tutor_pre = 0 if missing(high_tutor_pre)

* 变量标签（便于输出表格）
label define yesno 0 "否" 1 "是", replace
label values treat post did sample_clean yesno
label var treat "处理组(子女义务教育)"
label var post "政策后(2022年)"
label var did "DID交互项"
label var labor_part "母亲劳动参与"
label var work_hours "母亲周工作时长"
label var ln_income "母亲年收入对数"
label var informal "母亲非正规就业"
label var sample_clean "家庭学段一致样本"

drop if missing(labor_part, treat, post)
drop if mom_age < 18 | mom_age > 55

bysort mom_pid: egen n_year = count(cyear)
gen obs_id = _n

save "$output/双减_母亲劳动供给_混合截面_全样本.dta", replace

* 描述性统计与平衡性检验
estpost sum labor_part work_hours ln_income informal treat post did ///
       ln_tutor_fee ln_edu_spend mom_tutor_hours tutor_class private_tutor tutor_any ///
       school_service school_service_hours ///
       mom_age mom_age_sq marriage mom_edu urban family_size ln_finc ///
       child_age child_gender child_grade sample_clean sample_age_comp

esttab using "$output/表1_全样本描述性统计.rtf", replace label nogap ///
title("表1 全样本核心变量描述性统计") cells("N mean sd min max") ///
collabels("观测数" "均值" "标准差" "最小值" "最大值")

eststo y2018: estpost sum labor_part work_hours informal ln_tutor_fee ///
    mom_tutor_hours school_service school_service_hours mom_age mom_edu marriage urban family_size ln_finc if cyear==2018
eststo y2020: estpost sum labor_part work_hours informal ln_tutor_fee ///
    mom_tutor_hours school_service school_service_hours mom_age mom_edu marriage urban family_size ln_finc if cyear==2020
eststo y2022: estpost sum labor_part work_hours informal ln_tutor_fee ///
    mom_tutor_hours school_service school_service_hours mom_age mom_edu marriage urban family_size ln_finc if cyear==2022

esttab y2018 y2020 y2022 using "$output/表2_分年度描述性统计.rtf", replace ///
    main(mean) aux(sd) label nogap title("表2 分年度描述性统计") ///
    mtitles("2018(政策前)" "2020(政策前)" "2022(政策后)") stats(N, labels("观测数")) ///
    addnotes("括号内为标准差；2018/2020为政策实施前，2022为政策实施后。")
eststo clear

preserve
    keep if cyear == 2020
    estpost ttest labor_part work_hours ln_income ln_finc mom_age child_age ///
        mom_edu marriage urban tutor_any, by(treat)
    esttab using "$output/表3_政策前平衡性检验.rtf", replace se label nogap ///
        title("表3 政策前(2020)处理组与控制组平衡性检验") ///
        addnotes("DID识别依赖政策前趋势平行；须关注子女年龄等生命周期差异；水平差异由控制变量吸收。")
    estpost ttest labor_part child_age mom_age if sample_age_comp==1, by(treat)
    esttab using "$output/表3b_年龄可比子样本平衡性.rtf", replace se label nogap ///
        title("表3b 年龄可比子样本(处理6-16岁/对照3-6岁)政策前平衡性") ///
        addnotes("缓解学前与义务教育家庭生命周期不可比问题。")
restore

* 最终分析数据：默认使用学段一致子样本（提升可比性）
keep mom_pid fid cyear treat post did trend treat_trend treat_2018 treat_2020 treat_2022 wc3 provcd ///
     labor_part work_hours ln_income informal ///
     ln_tutor_fee ln_edu_spend mom_tutor_hours school_service school_service_hours tutor_fee wd5total ///
     tutor_class private_tutor tutor_any ///
     mom_age mom_age_sq mom_edu mom_health marriage urban hukou family_size ln_finc ///
     child_age child_gender child_grade dad_edu n_children n_year ///
     sample_clean sample_age_comp fam_mixed low_edu high_edu high_tutor_pre obs_id

* 全样本（含混合学段家庭）供稳健性对照
save "$output/双减_母亲劳动供给_最终数据_全样本含混合家庭.dta", replace

* 主分析样本：学段一致家庭
keep if sample_clean == 1
save "$output/双减_母亲劳动供给_最终数据.dta", replace

disp "==================== 数据处理完成 ===================="
disp "学段一致子样本观测数：" _N
tab treat post
tab school_service cyear, row

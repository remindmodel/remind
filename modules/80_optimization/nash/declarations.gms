*** |  (C) 2006-2024 Potsdam Institute for Climate Impact Research (PIK)
*** |  authors, and contributors see CITATION.cff file. This file is part
*** |  of REMIND and licensed under AGPL-3.0-or-later. Under Section 7 of
*** |  AGPL-3.0, you are granted additional permissions described in the
*** |  REMIND License Exception, version 1.0 (see LICENSE file).
*** |  Contact: remind@pik-potsdam.de
*** SOF ./modules/80_optimization/nash/declarations.gms

*** Note on units of trade items: TWa for primary energy (uranium: Mt Ur), T$ for good, GtC for permits

scalars
sm_fadeoutPriceAnticip            "Value of price anticipation fadeout (between 0 and 1)" /1/
s80_fadeoutPriceAnticip_firstIter "Iteration in which price anticipation fadeout starts" /0/
s80_runInDebug                    "Boolean: 1 if regions stayed infeasible in nash and debug mode started automatically after the parallel mode" /0/
;

parameters
*** Algorithm settings
p80_surplusMaxTolerance(all_enty)             "Maximum tolerable absolute residual market surplus in 2100 [TWa, T$, GtC]"
p80_costAdjNash_factor(all_enty)              "Strength of adjustment costs that limit trade patterns between iterations"
p80_priceAnticipStrength(all_enty)            "Strength of price anticipation that makes a region dampen its reaction to price changes between iterations"
p80_priceElasticity_yearly(all_enty)          "Yearly price adjustment elasticity"
p80_priceElasticity_intertemp(all_enty)       "Intertemporal price adjustment elasticity"

*** Values of the last iteration, used in the next iteration
p80_Xport0(tall,all_regi,all_enty)            "Exports (vm_Xport) [TWa, T$, GtC]"
p80_Mport0(tall,all_regi,all_enty)            "Imports (vm_Mport) [TWa, T$, GtC]"
p80_netXport0(tall,all_regi,all_enty)         "Net exports (v80_netXport) [TWa, T$, GtC]"
p80_taxrev0(tall,all_regi)                    "Tax revenue (vm_taxrev) [T$]"
p80_effGr0(ttot,all_regi,all_in)              "Efficiency (cesdata eff times vm_effGr), used for the spillover externality [1]"
p80_fuExtr0(ttot,all_regi,all_enty,rlf)       "Fuel extraction (vm_fuExtr) [TWa, uranium: Mt Ur]"
p80_co2eq0(ttot,all_regi)                     "Total greenhouse gas emissions (vm_co2eq) [GtCeq]"
p80_capCum0(ttot,all_regi,all_te)             "Cumulated capacity of learning technologies (vm_capCum) [TW or GtC/yr]"

*** Market volumes and surpluses
p80_regiMarketVolume(ttot,all_regi,all_enty)   "Regional market volume of a trade item [TWa, T$, GtC]"
p80_globMarketVolume(ttot,all_enty)            "Global market volume of a trade item [TWa, T$, GtC]"
p80_surplus(tall,all_enty,iteration)           "Global market surplus of a trade item (total exports minus total imports) [TWa, T$, GtC]"
p80_intertempSurplusRevenue(all_enty)          "Intertemporal value of the global market surplus [T$]"
p80_intertempMarketRevenue(all_enty)           "Intertemporal value of the global market volume [T$]"
p80_intertempMarketResidual(all_enty)          "Intertemporal absolute sum of the global market surplus [T$]"
p80_intertempMarketResidual_percent(iteration) "p80_intertempMarketResidual of all markets, normalised to consumption [%]"
p80_marketFailed(tall,all_enty)                "Boolean: 1 if the market surplus is beyond tolerance in the current iteration"

*** Price correction between iterations
p80_pvpFallback(ttot,all_enty)                     "Fallback price path from input/prices_NASH.inc, only used if reading prices from gdx fails [T$/TWa, uranium: T$/Mt Ur, perm: T$/GtC]"
p80_priceCorrect_intertemp(all_enty,iteration)     "Intertemporal price correction factor"
p80_priceCorrect_yearly(tall,all_enty,iteration)   "Yearly price correction factor"
p80_priceCorrect_stepSize(tall,all_enty,iteration) "Multiplier of the yearly price correction factor when the surplus keeps its sign over several iterations"
p80_surplusSignCounter(ttot,all_enty,iteration)    "Number of consecutive iterations in which the surplus had the same sign"

*** Price anticipation diagnostics
p80_fadeoutPriceAnticip_iter(iteration)                 "Fadeout of price anticipation (sm_fadeoutPriceAnticip) per iteration (between 0 and 1)"
p80_PriceChangePriceAnticipReg(ttot,all_enty,all_regi)  "Price change of a trade item due to price anticipation [%]"
o80_PriceChangePriceAnticipReg(ttot,all_enty,all_regi)  "Price change due to price anticipation, rounded to 0.1% (empty if all values are below 0.1%) [%]"
o80_PriceChangePriceAnticipRegMaxIter(ttot,iteration)   "Largest absolute value of o80_PriceChangePriceAnticipReg until 2100/2150 per iteration, rounded to 0.1% [%]"
p80_DevPriceAnticipReg(ttot,all_enty,all_regi)          "Deviation of the yearly export/import expenditure due to price anticipation [T$]"
p80_DevPriceAnticipGlob(ttot,all_enty)                  "Global sum of p80_DevPriceAnticipReg [T$]"
p80_DevPriceAnticipGlobIter(ttot,all_enty,iteration)    "p80_DevPriceAnticipGlob per iteration [T$]"
p80_DevPriceAnticipGlobAll(ttot)                        "p80_DevPriceAnticipGlob summed over all trade items [T$]"
p80_DevPriceAnticipGlobMax(ttot,all_enty)               "Maximum of p80_DevPriceAnticipGlob until the given year [T$]"
p80_DevPriceAnticipGlobAllMax(ttot)                     "Maximum of p80_DevPriceAnticipGlobAll until the given year [T$]"
p80_DevPriceAnticipGlobMax2100Iter(all_enty,iteration)  "Value in 2100 of p80_DevPriceAnticipGlobMax per iteration [T$]"
p80_DevPriceAnticipGlobAllMax2100Iter(iteration)        "Value in 2100 of p80_DevPriceAnticipGlobAllMax per iteration [T$]"

*** Model results tracked over iterations
p80_pvp_iter(ttot,all_enty,iteration)                 "Price on commodity markets (pm_pvp) [T$/TWa, uranium: T$/Mt Ur, perm: T$/GtC]"
p80_Mport_iter(ttot,all_regi,all_enty,iteration)      "Imports (vm_Mport) [TWa, T$, GtC]"
p80_Xport_iter(ttot,all_regi,all_enty,iteration)      "Exports (vm_Xport) [TWa, T$, GtC]"
p80_prodPe_iter(ttot,all_regi,all_enty,iteration)     "Primary energy production (vm_prodPe) [TWa, uranium: Mt Ur]"
p80_fuExtr_iter(ttot,all_regi,all_enty,rlf,iteration) "Fuel extraction (vm_fuExtr) [TWa, uranium: Mt Ur]"

*** Convergence indicators per iteration
p80_surplusMax_iter(all_enty,iteration,tall)          "Largest absolute residual market surplus until the given year [TWa, T$, GtC]"
p80_surplusMax2100(all_enty)                          "Largest absolute residual market surplus until 2100 [TWa, T$, GtC]"
p80_convNashTaxrev_iter(iteration,ttot,all_regi)      "Deviation of tax revenue from the last iteration, relative to GDP (0.01 = 1%) [1]"
p80_convNashObjVal_iter(iteration,all_regi)           "Deviation of the objective value from the last iteration with an optimum"
p80_globalBudget_absDev_iter(iteration)               "Absolute deviation of the global cumulated CO2 emissions budget from the target budget"
p80_regionalBudget_absDev_iter(iteration,all_regi)    "Absolute deviation of the regional cumulated CO2 emissions budgets from the target budgets"
p80_sccConvergenceMaxDeviation_iter(iteration)        "Maximum deviation of the SCC from the last iteration [%]"
p80_gmt_conv_iter(iteration)                          "Convergence indicator of the global mean temperature"
$ifthen.cm_implicitQttyTarget not "%cm_implicitQttyTarget%" == "off"
p80_implicitQttyTarget_dev_iter(iteration,ttot,ext_regi,qttyTarget,qttyTargetGroup) "Deviation of the quantity target from its target, relative for total targets and absolute (share points) for share targets"
$endif.cm_implicitQttyTarget

*** Solver status and run control
p80_handle(all_regi)                                              "Handle of the parallel solve"
p80_repy(all_regi,solveinfo80)                                    "Solver summary report"
p80_repy_iteration(all_regi,solveinfo80,iteration)                "Solver summary report (p80_repy) per Nash iteration"
p80_repy_nashitr_solitr(all_regi,solveinfo80,iteration,sol_itr)   "Solver summary report (p80_repy) per Nash iteration and solver iteration"
p80_repy_thisSolitr(all_regi,solveinfo80)                         "Solver summary report of the current solver iteration, only for regions solved in it"
p80_nashObjVal_lastOptim(all_regi)                                "Objective value (p80_repy objval) of the last iteration with an optimum"
o80_repyDeviation(all_regi)                                       "Display only: deviation of the objective value from the last optimal solution"
p80_SolNonOpt(all_regi)                                           "Boolean: 1 if the region has a non-optimal solution (modelstat 7) in the current iteration"
p80_trackConsecFail(all_regi)                                     "Number of consecutive solve failures of the region"

$ifthen.emiopt %emicapregi% == "none"
*** EMIOPT: iterative adjustment of regional permit budgets (only declared if emicapregi = none)
p80_eoMargPermBudg(all_regi)                  "Marginal of the permit budget restriction"
p80_eoMargEmiCum(all_regi)                    "Marginal of the cumulated emissions"
p80_eoWeights(all_regi)                       "Welfare weights, normalised to a sum of one"
p80_eoEmiMarg(all_regi)                       "Weighted marginal utility of emissions"
p80_eoEmiMargMax                              "Highest weighted marginal of emissions across regions, assigned to infeasible regions"
p80_eoMargAverage                             "Global average of the weighted marginals"
p80_eoMargDiff(all_regi)                      "Scaled deviation of the regional marginals from the global average"
p80_eoDeltaEmibudget                          "Total change in permit budget"
p80_eoMargDiffItr(all_regi,iteration)         "Scaled deviation of the regional marginals from the global average, per iteration"
p80_eoEmibudget1RegItr(all_regi,iteration)    "Corrected regional permit budgets, per iteration"
p80_eoEmibudgetDiffAbs(iteration)             "Convergence indicator: absolute change of the regional permit budgets"
$endif.emiopt
;

variables
v80_netXport(ttot,all_regi,all_enty)          "Net exports of a trade item (exports minus imports) [TWa, T$, GtC]"
v80_priceAnticipation(ttot,all_regi,all_enty) "Relative price change anticipated by a region due to its own change of net exports since the last iteration [1]"
;

positive variables
vm_costAdjNash(ttot,all_regi)                 "Adjustment costs for deviation from the trade structure of the last iteration (only non-zero in nash)"
;

equations
q80_netXport(ttot,all_regi,all_enty)          "Definition of net exports of a trade item (exports minus imports)"
q80_priceAnticipation(ttot,all_regi,all_enty) "Price anticipation: relative price change anticipated from the deviation of net exports (and taxes for good) compared to the last iteration"
q80_costAdjNash(ttot,all_regi)                "Nash adjustment costs of the anticipation of the difference in trade pattern compared to the last iteration, combined for all markets"
q80_budg_intertemp(all_regi)                  "Intertemporal trade balance (Nash mode only)"
q80_budgetPermRestr(all_regi)                 "Constrain regional permit budget to given regional emission budget"
;

option   p80_DevPriceAnticipGlobAll:3:0:1;
option   p80_DevPriceAnticipGlobAllMax:3:0:1;
option   o80_PriceChangePriceAnticipReg:1:2:1;
option   o80_PriceChangePriceAnticipRegMaxIter:1:1:1;


*** EOF ./modules/80_optimization/nash/declarations.gms

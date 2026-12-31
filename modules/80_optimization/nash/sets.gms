*** |  (C) 2006-2024 Potsdam Institute for Climate Impact Research (PIK)
*** |  authors, and contributors see CITATION.cff file. This file is part
*** |  of REMIND and licensed under AGPL-3.0-or-later. Under Section 7 of
*** |  AGPL-3.0, you are granted additional permissions described in the
*** |  REMIND License Exception, version 1.0 (see LICENSE file).
*** |  Contact: remind@pik-potsdam.de
*** SOF ./modules/80_optimization/nash/sets.gms

sets
solveinfo80	"Nash solution stats provided by solver"
/
*** see documentation: https://www.gams.com/latest/docs/UG_GAMSOutput.html#UG_GAMSOutput_ModelStatus
  solvestat "solver status (GAMS model attribute)"
  modelstat "model status (2: locally optimal, 4: infeasible, 7: intermediate non-optimal)"
  resusd    "solver time used in seconds"
  objval    "objective function value"
/

convMessage80   "Possible convergence criteria of the nash algorithm"
/
*** Always checked
  infes                    "a region is infeasible (neither optimal nor intermediate non-optimal)"
  surplus                  "residual surplus of trade markets not cleared within tolerance (p80_surplusMaxTolerance)"
  nonopt                   "objective value of non-optimal (status 7) solution too far below last optimal (cm_nashObjVal_tolerance)"
  DevPriceAnticip          "monetary deviation due to price anticipation above tolerance (cm_DevPriceAnticip_tolFactor)"
  IterationNumber          "minimum number of iterations not reached (5 EDGE-T iterations, all MAgPIE iterations if coupled)"
*** Checked depending on switch configurations
  taxconv                  "residual tax revenues above tolerance (cm_TaxConv_tolerance)"
  globalbudget             "global CO2 budget not matching target within tolerance (cm_budgetCO2_absDevTol)"
  peakbudget               "peak budget not matching target within tolerance (sm_peakbudget_diff_tolerance)"
  regiTarget               "regional emission market not matching target within tolerance (cm_emiMktTarget_tolerance)"
  regiBudget               "regional CO2 budget not matching target within tolerance (pm_regionalBudget_absDevTol)"
  NDC                      "regional emissions not matching NDC target within tolerance (cm_NDC_target_DevTol)"
  implicitEnergyTarget     "quantity target via implicit tax/subsidy not reached within tolerance (cm_implicitQttyTarget_tolerance)"
  cm_implicitPriceTarget   "final energy price target via implicit tax/subsidy not reached"
  cm_implicitPePriceTarget "primary energy price target via implicit tax/subsidy not reached"
  damage                   "damage iteration (temperature and social cost of carbon) not converged"
*** Not preventing convergence (display only)
  anticip                  "price anticipation factor above tolerance (cm_maxFadeOutPriceAnticip)"
/

activeConvMessage80(convMessage80) "Criteria checked in this run (switch-specific ones added in postsolve; used by remind2)"
/ infes, surplus, nonopt, DevPriceAnticip, IterationNumber /

showMessage80(convMessage80) "Criteria not met in the current iteration (dynamic, filled in postsolve, used for display)"
;

set trade80(all_enty) "Trade items handled by nash: all trade items except secondary energy";
trade80(all_enty) = tradePe(all_enty) + tradeMacro(all_enty);

*** EOF ./modules/80_optimization/nash/sets.gms

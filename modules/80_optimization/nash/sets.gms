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
  solvestat     "solver status (GAMS model attribute)"
  modelstat     "model status (2: locally optimal, 4: infeasible, 7: intermediate non-optimal)"
  resusd        "solver time used in seconds"
  objval        "objective function value"
/

convMessage80   "Possible criteria checked to allow convergence"
/
  infes                    "a region is infeasible (neither optimal nor intermediate non-optimal)"
  surplus                  "some trade markets have a residual surplus above tolerance"
  nonopt                   "non-optimal (status 7) solution too far from last optimal solution"
  taxconv                  "tax revenues not close enough to zero (if cm_TaxConvCheck = 1)"
  anticip                  "price anticipation fade-out terms not small enough (check only, not enforced)"
  globalbudget             "global CO2 budget target not reached within cm_budgetCO2_absDevTol"
  peakbudget               "peak budget difference above sm_peakbudget_diff_tolerance"
  regiTarget               "regional emission market target not reached"
  regiBudget               "regional CO2 budget target not reached"
  NDC                      "regional NDC emission target not reached within cm_NDC_target_DevTol"
  implicitEnergyTarget     "quantity target via implicit tax/subsidy not reached"
  cm_implicitPriceTarget   "final energy price target via implicit tax/subsidy not reached"
  cm_implicitPePriceTarget "primary energy price target via implicit tax/subsidy not reached"
  damage                   "damage iteration (temperature and social cost of carbon) not converged"
  DevPriceAnticip          "monetary deviation due to price anticipation above tolerance"
  IterationNumber          "minimum number of iterations not reached (needed for coupling with other models)"
/

showMessage80(convMessage80) "Criteria not met in the current iteration (dynamic, filled in postsolve, used for display)"

activeConvMessage80(convMessage80) "Criteria checked in this run (switch-specific ones added in postsolve; used by remind2)"
/ infes, surplus, nonopt, DevPriceAnticip, IterationNumber /
;

set trade80(all_enty) "Trade items handled by nash: all trade items except secondary energy";
trade80(all_enty) = tradePe(all_enty) + tradeMacro(all_enty);

*** EOF ./modules/80_optimization/nash/sets.gms

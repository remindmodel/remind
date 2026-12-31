*** |  (C) 2006-2024 Potsdam Institute for Climate Impact Research (PIK)
*** |  authors, and contributors see CITATION.cff file. This file is part
*** |  of REMIND and licensed under AGPL-3.0-or-later. Under Section 7 of
*** |  AGPL-3.0, you are granted additional permissions described in the
*** |  REMIND License Exception, version 1.0 (see LICENSE file).
*** |  Contact: remind@pik-potsdam.de
*** SOF ./modules/80_optimization/nash/datainput.gms


*** --------------- Convergence threshold for trade surplus ---------------
*** Choose the tolerance level with cm_nash_autoconverge: default (1), fine (2), coarse (3)
if(cm_nash_autoconverge > 0,
  p80_surplusMaxTolerance(tradePe) = 1.5 * sm_EJ_2_TWa;   !! 1.5 EJ, converted into internal unit TWa
  p80_surplusMaxTolerance("good") = 0.1;                  !! 0.1 T$
  p80_surplusMaxTolerance("perm") = 300 * sm_MtCO2_2_GtC; !! 300 MtCO2eq, converted into internal unit GtC

  p80_surplusMaxTolerance(trade80) $ (cm_nash_autoconverge = 2) = 0.2 * p80_surplusMaxTolerance(trade80);
  p80_surplusMaxTolerance(trade80) $ (cm_nash_autoconverge = 3) =   2 * p80_surplusMaxTolerance(trade80);
);


*** --------------- Technical parameters for Nash price algorithm ---------------

*' Nash adjustment costs: multiplicator to penalise trade patterns deviations from the last iteration.
*' Involves a trade-off (default value around 100):
*' - when too low, markets are unstable across iterations and cannot clear
*' - when too high, changes in trade patten over iterations are very slow and convergence takes longer
p80_costAdjNash_factor(trade80) = 100;
p80_costAdjNash_factor("perm") = 10;


*' Strength of price anticipation (see equation q80_priceAnticipation):
*' - when too low, price anticipation is weak and markets may oscillate
*' - when too high, price anticipation is strong and markets may converge slowly
p80_priceAnticipStrength(trade80) = 0.1;
p80_priceAnticipStrength("perm") = 0.2;


*' Price adjustment factor between iterations (value between zero and one):
*' - when too low, market surplus may diverge
*' - when too high, market surplus may oscillate

p80_priceElasticity_yearly(trade80) = 0.3;
p80_priceElasticity_yearly("perm") = 0.8;

p80_priceElasticity_intertemp(trade80) = 0;
p80_priceElasticity_intertemp("perm") = 0.04;


*** Optional switches to override defaults (items not listed keep the default values above)
$ifthen not "%cm_80_costAdj%" == "off"
parameter p80_costAdj_overwrite(all_enty) / %cm_80_costAdj% /;
p80_costAdjNash_factor(trade80) $ p80_costAdj_overwrite(trade80) = p80_costAdj_overwrite(trade80);
$endif
$ifthen not "%cm_80_anticipStrength%" == "off"
parameter p80_anticipStrength_overwrite(all_enty) / %cm_80_anticipStrength% /;
p80_priceAnticipStrength(trade80) $ p80_anticipStrength_overwrite(trade80) = p80_anticipStrength_overwrite(trade80);
$endif
$ifthen not "%cm_80_elastYearly%" == "off"
parameter p80_elastYearly_overwrite(all_enty) / %cm_80_elastYearly% /;
p80_priceElasticity_yearly(trade80) $ p80_elastYearly_overwrite(trade80) = p80_elastYearly_overwrite(trade80);
$endif
$ifthen not "%cm_80_elastIntertemp%" == "off"
parameter p80_elastIntertemp_overwrite(all_enty) / %cm_80_elastIntertemp% /;
p80_priceElasticity_intertemp(trade80) $ p80_elastIntertemp_overwrite(trade80) = p80_elastIntertemp_overwrite(trade80);
$endif


*** --------------- Initialise parameters ---------------
pm_w(regi) = 1; !! Negishi weights, not used in Nash
p80_repy(all_regi,solveinfo80) = 0;
p80_repy_iteration(all_regi,solveinfo80,iteration) = 0;
p80_nashObjVal_lastOptim(regi) = NA;


$ifthen.emiopt %emicapregi% == "none"
if (cm_emiscen = 6, !! budget
  p80_eoMargEmiCum(regi) = 0;
  p80_eoMargPermBudg(regi) = 0;
*** ML 20150609: initialisation of permit budget shares (emiopt version, no permit trade), convergence sensitive to initial allocation
*** ML 20161808: If you change pm_shPerm, ensure that sum(regi, pm_shPerm) = 1; otherwise, a mismatch between global 
*** and regional budgets will likely disturb results in runs with iterative adjustment
  pm_shPerm("2050",regi) = pm_pop("2050",regi) / sum(regi2, pm_pop("2050",regi2));  
);
$endif.emiopt

*** EOF ./modules/80_optimization/nash/datainput.gms

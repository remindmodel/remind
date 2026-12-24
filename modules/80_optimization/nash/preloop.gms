*** |  (C) 2006-2024 Potsdam Institute for Climate Impact Research (PIK)
*** |  authors, and contributors see CITATION.cff file. This file is part
*** |  of REMIND and licensed under AGPL-3.0-or-later. Under Section 7 of
*** |  AGPL-3.0, you are granted additional permissions described in the
*** |  REMIND License Exception, version 1.0 (see LICENSE file).
*** |  Contact: remind@pik-potsdam.de
*** SOF ./modules/80_optimization/nash/preloop.gms

***------------------------------------------------------------------------------
*** Use gdx to initialise prices, trade volumes etc
***------------------------------------------------------------------------------

*** read data from gdx with explicit instruction execute_loadpoint
Execute_Loadpoint 'input' pm_pvp      = pm_pvp;
Execute_Loadpoint 'input' vm_Xport.l  = vm_Xport.l;
Execute_Loadpoint 'input' vm_Mport.l  = vm_Mport.l;
Execute_Loadpoint 'input' vm_cons.l   = vm_cons.l;
Execute_Loadpoint 'input' vm_taxrev.l = vm_taxrev.l;
Execute_Loadpoint 'input' vm_fuExtr.l = vm_fuExtr.l;
Execute_Loadpoint 'input' vm_prodPe.l = vm_prodPe.l;

loop(ttot $ (ttot.val >= 2005),
*** in case price paths from the gdx are not valid, fall back to prices read from input/prices_NASH.inc
  loop(trade80 $ (pm_pvp(ttot,trade80) = NA or pm_pvp(ttot,trade80) < 1e-12 or pm_pvp(ttot,trade80) > 0.1),
    pm_pvp(ttot,trade80) = p80_pvpFallback(ttot,trade80);
    display 'Nash: Info: Could not load useful initial price from gdx, falling back to the one found in input/prices_NASH.inc. This should not be a problem, the runs can stil converge. ';
  );

*** set missing trade volumes to zero
  vm_Xport.l(ttot,regi,trade80) $ (vm_Xport.l(ttot,regi,trade80) = NA) = 0;
  vm_Mport.l(ttot,regi,trade80) $ (vm_Mport.l(ttot,regi,trade80) = NA) = 0;
);

*** initialise trade volumes and tax revenue of the "last iteration" from gdx
p80_Xport0(t,regi,trade80) = vm_Xport.l(t,regi,trade80);
p80_Mport0(t,regi,trade80) = vm_Mport.l(t,regi,trade80);
p80_netXport0(t,regi,trade80) = p80_Xport0(t,regi,trade80) - p80_Mport0(t,regi,trade80);
p80_taxrev0(t,regi) = vm_taxrev.l(t,regi);

*** initialise market volume for different trades; has to match calculation in nash/postsolve
p80_regiMarketVolume(t,regi,"good")  = vm_cons.l(t,regi);
p80_regiMarketVolume(t,regi,"perm")  = abs(pm_shPerm(t,regi) * pm_emicapglob("2050"));
p80_regiMarketVolume(t,regi,tradePe) = (sum(rlf, vm_fuExtr.l(t,regi,tradePe,rlf)) + vm_prodPe.l(t,regi,tradePe)) / 2;
p80_regiMarketVolume(t,regi,trade80) = max(sm_eps, p80_regiMarketVolume(t,regi,trade80)); !! ensure market volume is positive

*** Starting policy runs from permit prices that are all zero does not work; start from 49$/tCo2eq instead
if(cm_emiscen ne 1 and cm_emiscen ne 9 and smax(t, pm_pvp(t,"perm")) = 0,
  pm_pvp("2005","perm") = 0;
  loop(ttot $ (ttot.val > 2005),
    pm_pvp(ttot,"perm") = 49 * sm_DptCO2_2_TDpGtC * 1.05**(ttot.val - 2020) * pm_pvp(ttot,"good"); !! convert $/tCo2eq to T$/GtC
  );
);
*** if there is no permit trade, set the price to zero
pm_pvp(ttot,"perm") $ (cm_emiscen = 1 or cm_emiscen = 9) = 0;

*** AJS: for resource with price zero, fall back to previous period in order to avoid convergence problems (seen for peur in 2150)
loop(ttot $ (ttot.val > 2005),
  pm_pvp(ttot,tradePe) $ (pm_pvp(ttot,tradePe) = 0) = pm_pvp(ttot-1,tradePe);
);

*** save prices of the first iteration
p80_pvp_iter(ttot,trade80,"1") = pm_pvp(ttot,trade80);

*** debug display
display pm_pvp, p80_regiMarketVolume;
display p80_Xport0, p80_Mport0;
display p80_surplusMaxTolerance;

*** assign fake values for p80_repyLastOptim which gets initialised in nash/solve
p80_repyLastOptim(regi,solveinfo80) = NA;

*** EMIOPT
$ifthen.emiopt %emicapregi% == 'none' 
if(cm_emiscen = 6,
  pm_budgetCO2eq(regi) = pm_shPerm("2050",regi) * sm_budgetCO2eqGlob;
  display pm_shPerm, sm_budgetCO2eqGlob, pm_budgetCO2eq;
);
$endif.emiopt

*** EOF ./modules/80_optimization/nash/preloop.gms

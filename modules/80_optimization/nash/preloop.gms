*** |  (C) 2006-2024 Potsdam Institute for Climate Impact Research (PIK)
*** |  authors, and contributors see CITATION.cff file. This file is part
*** |  of REMIND and licensed under AGPL-3.0-or-later. Under Section 7 of
*** |  AGPL-3.0, you are granted additional permissions described in the
*** |  REMIND License Exception, version 1.0 (see LICENSE file).
*** |  Contact: remind@pik-potsdam.de
*** SOF ./modules/80_optimization/nash/preloop.gms

***------------------------------------------------------------------------------
*** Use input_gdx to initialise prices, trade volumes, etc.
***------------------------------------------------------------------------------

Execute_Loadpoint 'input' vm_Xport.l  = vm_Xport.l;
Execute_Loadpoint 'input' vm_Mport.l  = vm_Mport.l;
Execute_Loadpoint 'input' vm_cons.l   = vm_cons.l;
Execute_Loadpoint 'input' vm_taxrev.l = vm_taxrev.l;
Execute_Loadpoint 'input' vm_fuExtr.l = vm_fuExtr.l;
Execute_Loadpoint 'input' vm_prodPe.l = vm_prodPe.l;


*** --------------- Ensure initial prices are coherent ---------------

*** Replace invalid input_gdx prices by fallback prices from input/prices_NASH.inc
$include "./modules/80_optimization/nash/input/prices_NASH.inc";
loop((ttot,trade80) $ (pm_pvp(ttot,trade80) = NA or pm_pvp(ttot,trade80) < 1e-12 or pm_pvp(ttot,trade80) > 0.1),
  pm_pvp(ttot,trade80) = p80_pvpFallback(ttot,trade80);
  display 'Nash: Info: input_gdx contains invalid prices, using fallback prices in input/prices_NASH.inc. The runs may stil converge. ';
);

*** Primary energies with price exactly zero fall back to previous period
pm_pvp(ttot,tradePe) $ (ttot.val > 2005 and pm_pvp(ttot,tradePe) = 0) = pm_pvp(ttot-1,tradePe);

*** Set permit prices to 50$/tCO2eq in 2025 (relative to the price of goods) on an exponential growth of 5%/yr 
if(cm_emiscen = 1 or cm_emiscen = 9,
  pm_pvp(t,"perm") = 0;
elseif(smax(t, pm_pvp(t,"perm")) = 0),
  pm_pvp(t,"perm") = 50 * sm_DptCO2_2_TDpGtC * 1.05**(t.val - 2025) * pm_pvp(t,"good");
);

display pm_pvp;


*** --------------- Ensure initial trade volumes and taxes are coherent ---------------

*** Set missing trade volumes to zero
vm_Xport.l(ttot,regi,trade80) $ (ttot.val >= 2005 and vm_Xport.l(ttot,regi,trade80) = NA) = 0;
vm_Mport.l(ttot,regi,trade80) $ (ttot.val >= 2005 and vm_Mport.l(ttot,regi,trade80) = NA) = 0;

*** Initialise trade volumes and tax revenue of the "last iteration" from input_gdx
p80_Xport0(t,regi,trade80) = vm_Xport.l(t,regi,trade80);
p80_Mport0(t,regi,trade80) = vm_Mport.l(t,regi,trade80);
p80_netXport0(t,regi,trade80) = p80_Xport0(t,regi,trade80) - p80_Mport0(t,regi,trade80);
p80_taxrev0(t,regi) = vm_taxrev.l(t,regi);

*** Initialise market volume for different trades; has to match calculation in nash/postsolve
p80_regiMarketVolume(t,regi,"good")  = vm_cons.l(t,regi);
p80_regiMarketVolume(t,regi,"perm")  = abs(pm_shPerm(t,regi) * pm_emicapglob("2050"));
p80_regiMarketVolume(t,regi,tradePe) = (sum(rlf, vm_fuExtr.l(t,regi,tradePe,rlf)) + vm_prodPe.l(t,regi,tradePe)) / 2;
p80_regiMarketVolume(t,regi,trade80) = max(sm_eps, p80_regiMarketVolume(t,regi,trade80)); !! ensure market volume is positive

display p80_Xport0, p80_Mport0, p80_regiMarketVolume;


$ifthen.emiopt %emicapregi% == 'none' 
*** EMIOPT
if(cm_emiscen = 6,
  pm_budgetCO2eq(regi) = pm_shPerm("2050",regi) * sm_budgetCO2eqGlob;
  display pm_shPerm, sm_budgetCO2eqGlob, pm_budgetCO2eq;
);
$endif.emiopt

*** EOF ./modules/80_optimization/nash/preloop.gms

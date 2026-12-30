*** |  (C) 2006-2024 Potsdam Institute for Climate Impact Research (PIK)
*** |  authors, and contributors see CITATION.cff file. This file is part
*** |  of REMIND and licensed under AGPL-3.0-or-later. Under Section 7 of
*** |  AGPL-3.0, you are granted additional permissions described in the
*** |  REMIND License Exception, version 1.0 (see LICENSE file).
*** |  Contact: remind@pik-potsdam.de
*** SOF ./modules/80_optimization/nash/presolve.gms

*** The optimisation of a region requires information about other regions for certain model mechanisms
*** (spillover externality, global emissions, global fuel extraction, technological learning).
*** This calculation uses the fixed values of the previous iteration or the last feasible solution.  
loop(ttot $ (ttot.val >= 2005),
*** For feasible regions, store the value of last iteration (infeasible regions keep their last feasible values)
  loop(regi $ (pm_SolNonInfes(regi) = 1),
    p80_effGr0(ttot,regi,in)        = pm_cesdata("2005",regi,in,"eff") * vm_effGr.l(ttot,regi,in);
    p80_fuExtr0(ttot,regi,enty,rlf) = vm_fuExtr.l(ttot,regi,enty,rlf);
    p80_co2eq0(ttot,regi)           = vm_co2eq.l(ttot,regi);
    p80_capCum0(ttot,regi,teLearn)  = vm_capCum.l(ttot,regi,teLearn);
  );

*** Compute sum of foreign variables needed for regional optimisation
  pm_cumEff(ttot,regi,in)              = sum(regi2 $ (not sameas(regi,regi2)), p80_effGr0(ttot,regi2,in));
  pm_co2eqForeign(ttot,regi)           = sum(regi2 $ (not sameas(regi,regi2)), p80_co2eq0(ttot,regi2));
  pm_fuExtrForeign(ttot,regi,enty,rlf) = sum(regi2 $ (not sameas(regi,regi2)), p80_fuExtr0(ttot,regi2,enty,rlf));
  pm_capCumForeign(ttot,regi,teLearn)  = sum(regi2 $ (not sameas(regi,regi2)), p80_capCum0(ttot,regi2,teLearn));
);

*** If cm_LearningSpillover is 0, the foreign capacity in technology learning is fixed to the level of 2025.
*** This simulates a world of protectionism with no further foreign technology learning spillover.
pm_capCumForeign(ttot,regi,teLearn) $ (ttot.val > 2025 and cm_LearningSpillover = 0)
  = sum(regi2 $ (not sameas(regi,regi2)), p80_capCum0("2025",regi2,teLearn));

display pm_cumEff, pm_co2eqForeign, pm_fuExtrForeign, pm_capCumForeign;
*** EOF ./modules/80_optimization/nash/presolve.gms

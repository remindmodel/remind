*** |  (C) 2006-2024 Potsdam Institute for Climate Impact Research (PIK)
*** |  authors, and contributors see CITATION.cff file. This file is part
*** |  of REMIND and licensed under AGPL-3.0-or-later. Under Section 7 of
*** |  AGPL-3.0, you are granted additional permissions described in the
*** |  REMIND License Exception, version 1.0 (see LICENSE file).
*** |  Contact: remind@pik-potsdam.de
*** SOF ./modules/80_optimization/nash/equations.gms

*' @equations

q80_netXport(ttot,regi,trade80) $ (ttot.val >= 2005) ..
  v80_netXport(ttot,regi,trade80) =e= vm_Xport(ttot,regi,trade80) - vm_Mport(ttot,regi,trade80);


*' Price anticipation mechanism: a region anticipates that increasing its own exports compared to previous iteration
*' will lower global prices, and vice versa. The mechanism fades out over iterations so that trade patterns stabilise.
*' Example for a given region and trade item:
*'  Assume the total market volume is 100, and the region exports 5 in iteration 1 and 20 in iteration 2.
*'  The price anticipation is then (5 - 20) / 100 = -15%
*'  The regional optimisation will act as if prices were 15% lower than they are in iteration 2, which will reduce its exports.
*'  Value -15% is multiplied by factor p80_priceAnticipStrength specific to each trade item and by fade-out factor sm_fadeoutPriceAnticip.
q80_priceAnticipation(t,regi,trade80) ..
  v80_priceAnticipation(t,regi,trade80)
  =e=
    sm_fadeoutPriceAnticip
  * p80_priceAnticipStrength(trade80)
  * (p80_netXport0(t,regi,trade80) - v80_netXport(t,regi,trade80)
    - (p80_taxrev0(t,regi) - vm_taxrev(t,regi)) $ (sameas(trade80,"good") and t.val > 2005))
  / (p80_regiMarketVolume(t,regi,trade80) + sm_eps);


*' The intertemporal trade balance of each region must be zero. Its terms are:
*' 1. foreign assets in 2005
*' 2. sum over all timesteps of (timestep duration * value of trade in this timestep):
*'   a) net agricultural exports
*'   b) trade balance of the capacity trade realisation
*'   c) value of net exports of all other trade items, adjusted for the price anticipation (only defined in optimisation years)
q80_budg_intertemp(regi) ..
  0 =e=
  pm_nfa_start(regi) * pm_pvp("2005","good") !! net value foreign assets in 2005
+ sum(ttot $ (ttot.val >= 2005),
    pm_ts(ttot) !! duration of the timestep (average between previous and next timesteps)
  * ( pm_pvp(ttot,"good") * pm_NXagr(ttot,regi) !! net value agricultural exports
    + vm_capacityTradeBalance(ttot,regi) !! trade balance for 24_trade capacity realisation
    + sum(trade80 $ (not tradeCap(trade80)),
          v80_netXport(ttot,regi,trade80) * pm_pvp(ttot,trade80) !! net value of exports
        * (1 + v80_priceAnticipation(ttot,regi,trade80) $ (ttot.val >= cm_startyear)) !! price anticipation (only from cm_startyear)
      )
    )
  );

*' Quadratic adjustment costs penalising deviations of trade volumes from previous iteration.
*' This cost directly enters the budget equation to penalise deviations from previous iteration.
*' Formula: cost = factor * price * (trade balance deviation)^2 / trade volume
*'               = factor * revenue deviation * relative trade deviation
q80_costAdjNash(t,regi) ..
  vm_costAdjNash(t,regi)
  =e=
  sum(trade80,
      p80_costAdjNash_factor(trade80)
    * pm_pvp(t,trade80)
    * power(p80_netXport0(t,regi,trade80) - v80_netXport(t,regi,trade80), 2)
    / (p80_regiMarketVolume(t,regi,trade80) + sm_eps)
  );

*' Constrain regional permit budget to given regional emission budget: permits cannot exceed remaining budget after cm_startyear
q80_budgetPermRestr(regi) $ (cm_emiscen = 6 or cm_emiscen = 4) ..
    sum(ttot $ (ttot.val < sm_endBudgetCO2eq and ttot.val >= cm_startyear), pm_ts(ttot) * vm_perm(ttot,regi))
  + sum(ttot $ (ttot.val = sm_endBudgetCO2eq), pm_ts(ttot) / 2 * vm_perm(ttot,regi))
  =l=
  pm_budgetCO2eq(regi) - sum(ttot $ (ttot.val >= 2005 and ttot.val < cm_startyear), pm_ts(ttot) * vm_co2eq(ttot,regi));

*' @stop
*** EOF ./modules/80_optimization/nash/equations.gms

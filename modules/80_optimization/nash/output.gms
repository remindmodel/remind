*** |  (C) 2006-2024 Potsdam Institute for Climate Impact Research (PIK)
*** |  authors, and contributors see CITATION.cff file. This file is part
*** |  of REMIND and licensed under AGPL-3.0-or-later. Under Section 7 of
*** |  AGPL-3.0, you are granted additional permissions described in the
*** |  REMIND License Exception, version 1.0 (see LICENSE file).
*** |  Contact: remind@pik-potsdam.de
*** SOF ./modules/80_optimization/nash/output.gms


option decimals = 3;
display "################################################################################################";
display "####################################  Nash Solution Report  ####################################";
display "################################################################################################";
if(sm_runConverged = 0, !! end with failure message if max number of iterations is reached without convergence
  display "################# Run did NOT converge within the maximum number of iterations #################"
  display "#### The reasons for failing to converge are listed in the 'Convergence diagnostics' above.";
else !! successful convergence
	display "######################################## Run converged #########################################";
	display "#### Number of iterations until convergence:", o_iterationNumber;
	display "#### Model solution parameters of last iteration: ", p80_repy;
	display "#### Residual market surpluses in 2100:",  p80_surplusMax2100;
	display "#### Residual market tolerance:", p80_surplusMaxTolerance;
);
display "#### See residual market surplus in 'Trade convergence indicators' above (p80_defic_trade, p80_defic_sum, p80_defic_sum_rel).";
display "################################################################################################";
display "################################################################################################";




*** Save prices and trade for Nash solution (may serve as start prices and trade volumes in folder 80_optimization/nash/input)
file prices_NASH;
put prices_NASH;
put '*** File was written by nash module, containing price paths. Nash runs dont depend on it. Copy to 80_optimization/nash/input/prices_NASH.inc in case you experience convergence problems.';
put /;
loop(trade$(NOT tradeSe(trade)),
    loop(ttot$(ttot.val >= 2005),
         put 'p80_pvpFallback("'ttot.te(ttot):0:0'","'trade.tl:0:0'")=' pm_pvp(ttot,trade):12:8, ';'; put /;
    );
);
putclose prices_NASH;


*** Write out debug info on price paths and surpluses for all iterations.
*** The file is formated in columns as follows: | Experiment title | Region | Year | Iteration | Market | surplus | price |  ..
file nash_info_convergence / "nash_info_convergence.csv" / ;
put nash_info_convergence;
put 'Scenario',',','Region',',','Year',',','Iteration',',',"Market",",","p80_surplus",",","p80_pvp_iter",",","p80_surplusMax_iter",",","p80_surplusMaxRel",",":0 ;
put /;
loop(ttot$(ttot.val >= 2005),
    loop(iteration$(iteration.val <= cm_iteration_max),
	loop(trade$(NOT tradeSe(trade)),
	    put '%c_expname%',",";
	    put "glob",",";
	    put ttot.val:0:0,',';
	    put iteration.val:0:0,',';
	    put trade.tl,",";
	    put p80_surplus(ttot,trade,iteration):12:8,",";
	    put p80_pvp_iter(ttot,trade,iteration):12:8,"," ;
	    put p80_surplusMax_iter(trade,iteration,ttot):12:8,",";
	    put p80_surplusMaxRel(trade,iteration,ttot):12:8,",";
	    put /;
	);
    );
  );
putclose nash_info_convergence;

*** EOF ./modules/80_optimization/nash/output.gms

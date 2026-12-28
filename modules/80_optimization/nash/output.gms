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
if(cm_nash_autoconverge = 0, !! fixed number of iterations, convergence is not enforced
  display "####################### All iterations terminated (no convergence check) #######################";
  display "#### cm_nash_autoconverge = 0, number of iterations fixed to cm_iteration_max:", cm_iteration_max;
  display "#### Check the 'Convergence diagnostics' above and the surpluses in p80_surplusMax2100:", p80_surplusMax2100;
elseif(sm_runConverged = 0), !! end with failure message if max number of iterations is reached without convergence
  display "################# Run did NOT converge within the maximum number of iterations #################"
  display "#### Reasons for failing to converge are listed in the 'Convergence diagnostics' above.";
else !! successful convergence
	display "######################################## Run converged #########################################";
	display "#### Number of iterations until convergence:", o_iterationNumber;
	display "#### Model solution parameters of last iteration: ", p80_repy;
	display "#### Residual market surpluses in 2100:",  p80_surplusMax2100;
	display "#### Residual market tolerance:", p80_surplusMaxTolerance;
);
display "#### See residual market surplus in 'Trade convergence indicators' above (p80_defic_...).";
display "################################################################################################";
display "################################################################################################";




*** Save prices and trade for Nash solution (may serve as start prices and trade volumes in folder 80_optimization/nash/input)
file prices_NASH;
put prices_NASH;
put '*** Price paths written by nash module. Copy to 80_optimization/nash/input/prices_NASH.inc to use as price input fallback.';
put /;
loop(trade80,
  loop(ttot $ (ttot.val >= 2005),
    put 'p80_pvpFallback("'ttot.te(ttot):0:0'","'trade80.tl:0:0'") =' pm_pvp(ttot,trade80):12:8, ';'; put /;
  );
);
putclose prices_NASH;


*** Write out debug info on price paths and surpluses for all iterations.
*** The file is formated in columns as follows: | Scenario | Region | Year | Iteration | Market | surplus | price |  ..
file nash_info_convergence / "nash_info_convergence.csv" / ;
put nash_info_convergence;
put 'Scenario',',','Region',',','Year',',','Iteration',',',"Market",",","p80_surplus",",","p80_pvp_iter",",","p80_surplusMax_iter",",","p80_surplusMaxRel",",":0 ;
put /;
loop(ttot $ (ttot.val >= 2005),
  loop(iteration $ (iteration.val <= o_iterationNumber),
	  loop(trade80,
	    put '%c_expname%',",";
	    put "glob",",";
	    put ttot.val:0:0,',';
	    put iteration.val:0:0,',';
	    put trade80.tl,",";
	    put p80_surplus(ttot,trade80,iteration):12:8,",";
	    put p80_pvp_iter(ttot,trade80,iteration):12:8,"," ;
	    put p80_surplusMax_iter(trade80,iteration,ttot):12:8,",";
	    put p80_surplusMaxRel(trade80,iteration,ttot):12:8,",";
	    put /;
  	);
  );
);
putclose nash_info_convergence;

*** EOF ./modules/80_optimization/nash/output.gms

*** |  (C) 2006-2024 Potsdam Institute for Climate Impact Research (PIK)
*** |  authors, and contributors see CITATION.cff file. This file is part
*** |  of REMIND and licensed under AGPL-3.0-or-later. Under Section 7 of
*** |  AGPL-3.0, you are granted additional permissions described in the
*** |  REMIND License Exception, version 1.0 (see LICENSE file).
*** |  Contact: remind@pik-potsdam.de
*** SOF ./modules/80_optimization/nash/realization.gms

*' @description
*' In Nash mode, regions are optimised independently (in parallel), and global trade prices are updated between iterations.
*' Each iteration follows the same structure:
*'  - regions optimise their welfare independantly, trading primary energy, goods and permits using fixed global prices
*'  - global prices adjust to aim for equality between global imports and exports (market-clearing condition)
*'  - various convergence criteria are checked: market clearing, regional targets, optimality, sufficient iterations, etc.
*' Once convergence is reached, the run stops and outputs its final solution.
*'
*' Initial values for trade patterns, prices etc. are taken from path_gdx (input.gdx), or from input/prices_NASH.inc as a fallback.
*'
*' Price update: if a certain trade has a positive surplus, it means that the global price is too high and should be reduced.
*'   Price corrections apply for each time step (yearly) and for the entire time horizon (intertemporal); they are
*'   proportional to the market surplus and an elasticity parameter.
*'
*' Stabilisation mechanisms: two mechanisms dampen the price corrections to avoid large variations or oscillations between
*'   iterations (see equations.gms). Quadratic adjustment costs penalise regions for deviating from their trade patterns of the
*'   previous iteration. Price anticipation makes regions underestimate the price changes so that their trade response is smoother.
*'   Both mechanisms fade out over iterations when trade patterns stabilise.
*'
*' Inter-regional spill-over: for learning-by-doing technologies (teLearn), every region benefits from the learning
*'   achieved in other regions. To internalise this externality, the module 22_subsidizeLearning implements a subsidy
*'   on the investment cost of learning technologies.

*####################### R SECTION START (PHASES) ##############################
$Ifi "%phase%" == "sets" $include "./modules/80_optimization/nash/sets.gms"
$Ifi "%phase%" == "declarations" $include "./modules/80_optimization/nash/declarations.gms"
$Ifi "%phase%" == "datainput" $include "./modules/80_optimization/nash/datainput.gms"
$Ifi "%phase%" == "equations" $include "./modules/80_optimization/nash/equations.gms"
$Ifi "%phase%" == "preloop" $include "./modules/80_optimization/nash/preloop.gms"
$Ifi "%phase%" == "bounds" $include "./modules/80_optimization/nash/bounds.gms"
$Ifi "%phase%" == "presolve" $include "./modules/80_optimization/nash/presolve.gms"
$Ifi "%phase%" == "solve" $include "./modules/80_optimization/nash/solve.gms"
$Ifi "%phase%" == "postsolve" $include "./modules/80_optimization/nash/postsolve.gms"
$Ifi "%phase%" == "output" $include "./modules/80_optimization/nash/output.gms"
*######################## R SECTION END (PHASES) ###############################
*** EOF ./modules/80_optimization/nash/realization.gms

*** |  (C) 2006-2024 Potsdam Institute for Climate Impact Research (PIK)
*** |  authors, and contributors see CITATION.cff file. This file is part
*** |  of REMIND and licensed under AGPL-3.0-or-later. Under Section 7 of
*** |  AGPL-3.0, you are granted additional permissions described in the
*** |  REMIND License Exception, version 1.0 (see LICENSE file).
*** |  Contact: remind@pik-potsdam.de
*** SOF ./modules/80_optimization/nash/realization.gms

*' @description
*' In Nash mode, regions are optimised independantly (in parallel), and global trade prices are updated between iterations.
*' Within an iteration, regions trade on energy, goods and permit markets using fixed global prices.
*' Between iterations, prices are adjusted to ensure equality between global imports and exports (market-clearing condition).
*' Initial values for trade patterns, prices etc. are taken from path_gdx (input.gdx).
*'
*' Learning-by-doing technologies (teLearn) cause an inter-regional spill-over: every region benefits from the learning
*' achieved in other regions. To internalise this externality, the module 22_subsidizeLearning implements a subsidy
*' on the investment cost of learning technologies.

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
$Ifi "%phase%" == "postsolve" $include "./modules/80_optimization/nash/postsolve_emiscen6.gms"
$Ifi "%phase%" == "output" $include "./modules/80_optimization/nash/output.gms"
*######################## R SECTION END (PHASES) ###############################
*** EOF ./modules/80_optimization/nash/realization.gms

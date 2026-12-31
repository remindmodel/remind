*** |  (C) 2006-2024 Potsdam Institute for Climate Impact Research (PIK)
*** |  authors, and contributors see CITATION.cff file. This file is part
*** |  of REMIND and licensed under AGPL-3.0-or-later. Under Section 7 of
*** |  AGPL-3.0, you are granted additional permissions described in the
*** |  REMIND License Exception, version 1.0 (see LICENSE file).
*** |  Contact: remind@pik-potsdam.de
*** SOF ./modules/51_internalizeDamages/KWTCintItr/declarations.gms

parameters
p51_SCCies(all_regi)	"intertemporal elasticity of substitution for SCC calculation"
p51_SCCprtp(all_regi)	"pure rate of time preference for SCC calculation"
$ifthen not "%cm_SCCies%" == "off"
p51_extRegiSCCies(ext_regi)	"SCC elasticity (extended regions)" / %cm_SCCies% /
$endif
$ifthen not "%cm_SCCprtp%" == "off"
p51_extRegiSCCprtp(ext_regi)	"SCC time preference (extended regions)" / %cm_SCCprtp% /
$endif


p51_marginalDamageCumulKW(tall,tall,all_regi) "marginal cumulative damage damages"
p51_marginalDamageCumulTC(tall,tall,iso) "marginal cumulative damage damages"
p51_scc(tall) "Social cost of carbon (due to GDP damages) [$ per tCO2eq]"
p51_sccLastItr(tall) "Social cost of carbon (due to GDP damages) from last iteration [$ per tCO2eq]"
p51_sccParts(tall,tall,all_regi) "Social cost of carbon components (time, region)"
p51_sccPartsTC(tall,tall,all_regi) "Social cost of carbon components (time, region)"

pm_sccConvergenceMaxDeviation "max deviation of SCC from last iteration [percent]"
pm_taxCO2eqSCC(ttot,all_regi) "carbon tax component due to damages (social cost of carbon) [T$/GtCeq]"
pm_GDPGross(tall,all_regi) "gross GDP (before damages) [T$]"
;

*** EOF ./modules/51_internalizeDamages/KWTCintItr/declarations.gms

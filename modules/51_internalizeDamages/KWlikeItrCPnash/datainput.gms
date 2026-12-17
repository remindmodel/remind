*** |  (C) 2006-2024 Potsdam Institute for Climate Impact Research (PIK)
*** |  authors, and contributors see CITATION.cff file. This file is part
*** |  of REMIND and licensed under AGPL-3.0-or-later. Under Section 7 of
*** |  AGPL-3.0, you are granted additional permissions described in the
*** |  REMIND License Exception, version 1.0 (see LICENSE file).
*** |  Contact: remind@pik-potsdam.de
*** SOF ./modules/51_internalizeDamages/KWlikeItrCPnash/datainput.gms

* satisfy dependencies
$ifi not %damages% == 'KWLike' abort "module internalizeDamages=KWlikeItrCPnash requires module damages=KWLike";
$ifi not %cm_magicc_temperatureImpulseResponse% == 'on' abort "module internalizeDamages=KWlikeItrCPnash requires cm_magicc_temperatureImpulseResponse=on";

p51_SCCies(regi) = pm_ies(regi);
$ifthen not "%cm_SCCies%" == "off"
loop(ext_regi$p51_extRegiSCCies(ext_regi),
  p51_SCCies(regi)$(regi_group(ext_regi,regi)) = p51_extRegiSCCies(ext_regi);
);
$endif

p51_SCCprtp(regi) = pm_prtp(regi);
$ifthen not "%cm_SCCprtp%" == "off"
loop(ext_regi$p51_extRegiSCCprtp(ext_regi),
  p51_SCCprtp(regi)$(regi_group(ext_regi,regi)) = p51_extRegiSCCprtp(ext_regi);
);
$endif


*inital guess carbon tax for 1st iter. Does not influence solution point.
p51_scc(tall,regi) = 0;
p51_scc("2025",regi) = 20;
p51_scc(tall,regi)$(tall.val ge 2025 and tall.val le 2150) = p51_scc("2025",regi)*(1+0.025*(tall.val-2025));

pm_taxCO2eqSCC(ttot,regi)$(ttot.val ge 2010) = p51_scc(ttot,regi) * sm_DptCO2_2_TDpGtC;

*** EOF ./modules/51_internalizeDamages/KWlikeItrCPnash/datainput.gms

*** |  (C) 2006-2024 Potsdam Institute for Climate Impact Research (PIK)
*** |  authors, and contributors see CITATION.cff file. This file is part
*** |  of REMIND and licensed under AGPL-3.0-or-later. Under Section 7 of
*** |  AGPL-3.0, you are granted additional permissions described in the
*** |  REMIND License Exception, version 1.0 (see LICENSE file).
*** |  Contact: remind@pik-potsdam.de
*** SOF ./modules/51_internalizeDamages/LabItr/datainput.gms

* satisfy dependencies
$ifi not %damages% == 'Labor' abort "module internalizeDamages=LabItr requires module damages=Labor";
$ifi not %cm_magicc_temperatureImpulseResponse% == 'on' abort "module internalizeDamages=DiceLikeItr requires cm_magicc_temperatureImpulseResponse=on";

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

p51_lab(ttot,regi) = pm_lab(ttot,regi);
p51_labXi(ttot,regi) = pm_cesdata(ttot,regi,"lab","xi");
p51_labRho(ttot,regi) = pm_cesdata(ttot,regi,"inco","rho");
p51_labEff(ttot,regi) = pm_cesdata(ttot,regi,"lab","eff");
p51_labEffgr(ttot,regi) = pm_cesdata(ttot,regi,"lab","effgr");

*init carbon tax for 1st iter
p51_scc(tall) = 0;
p51_scc("2025") = 20;
p51_scc(tall)$(tall.val ge 2025 and tall.val le 2150) = p51_scc("2025")*(1+0.025*(tall.val-2025));

pm_taxCO2eqSCC(ttot,regi)$(ttot.val ge 2010) = p51_scc(ttot) * sm_DptCO2_2_TDpGtC;

*** EOF ./modules/51_internalizeDamages/LabItr/datainput.gms


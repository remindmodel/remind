*** |  (C) 2006-2024 Potsdam Institute for Climate Impact Research (PIK)
*** |  authors, and contributors see CITATION.cff file. This file is part
*** |  of REMIND and licensed under AGPL-3.0-or-later. Under Section 7 of
*** |  AGPL-3.0, you are granted additional permissions described in the
*** |  REMIND License Exception, version 1.0 (see LICENSE file).
*** |  Contact: remind@pik-potsdam.de
*** SOF ./core/datainput.gms

*** technical. initialize parameters so that they are read from gdx
vm_co2eq.l(ttot,regi) = 0;
vm_emiAll.l(ttot,regi,enty) = 0;
vm_emiCO2Sector.l(ttot,all_regi,emi_sectors) = 0;
pm_taxCO2eqSum(ttot,regi) = 0;

*** initialize parameter (avoid compilation errors)
*** do this at the start of datainput to prevent accidental overwriting
pm_SolNonInfes(regi) = 1; !! assume the starting point came from a feasible solution
pm_capCum0(ttot,regi,teLearn)$( (ttot.val ge 2005) and  (pm_SolNonInfes(regi) eq 1)) = 0;

*** Initialise to avoid compilation errors in presolve if variable not in input.gdx
vm_demFeForEs.L(t,regi,entyFe,esty,teEs) = 0;
vm_demFeForEs.L(t,regi,fe2es(entyFe,esty,teEs)) = 0.1;

*** -------- initial declaration of parameters for iterative target adjustment
pm_taxCO2eq_anchor_iterationdiff(t) = 0;

*------------------------------------------------------------------------------------
***                        calculations based on sets
*------------------------------------------------------------------------------------
pm_ttot_val(ttot) = ttot.val;
p_tall_val(tall) = tall.val;

pm_ts(ttot) = (pm_ttot_val(ttot+1)-(pm_ttot_val(ttot-1)))/2;
pm_ts("1900") = 2.5;
pm_ts(ttot)$(ord(ttot) eq card(ttot)) = 27;
pm_dt("1900") = 5;
pm_dt(ttot)$(ttot.val > 1900) = ttot.val - pm_ttot_val(ttot-1);
display pm_ts, pm_dt;

loop(ttot,
    loop(tall$((ttot.val le tall.val) AND (pm_ttot_val(ttot+1) ge tall.val)),
         pm_interpolWeight_ttot_tall(tall) = ( p_tall_val(tall) - pm_ttot_val(ttot) ) / ( pm_ttot_val(ttot+1) - pm_ttot_val(ttot) );
    );
);

pm_tall_2_ttot(tall, ttot)$((ttot.val lt tall.val) AND (pm_ttot_val(ttot+1) gt tall.val)) = Yes;
pm_ttot_2_tall(ttot,tall)$((ttot.val = tall.val) ) = Yes;

*** define pm_prtp according to cm_prtpScen:
if(cm_prtpScen eq 1, pm_prtp(regi) = 0.015);
if(cm_prtpScen eq 3, pm_prtp(regi) = 0.03);
pm_ies(regi) = 2./3.;

*------------------------------------------------------------------------------------
*------------------------------------------------------------------------------------
***                                macro-economy
*------------------------------------------------------------------------------------
*------------------------------------------------------------------------------------
*** load population data
table f_pop(tall,all_regi,all_GDPpopScen)        "Population data"
$ondelim
$include "./core/input/f_pop.cs3r"
$offdelim
;
pm_pop(tall,all_regi) = f_pop(tall,all_regi,"%cm_GDPpopScen%") / 1000;  !! rescale unit from [million people] to [billion] people

*** load labour data
table f_lab(tall,all_regi,all_GDPpopScen)        "Labour data"
$ondelim
$include "./core/input/f_lab.cs3r"
$offdelim
;
pm_lab(tall,all_regi) = f_lab(tall,all_regi,"%cm_GDPpopScen%") / 1000; !! rescale unit from [million people] to [billion] people

display pm_pop, pm_lab;

*** load PPP-MER conversion factor data
parameter pm_shPPPMER(all_regi)        "PPP ratio for calculating GDP|PPP from GDP|MER"
/
$ondelim
$include "./core/input/pm_shPPPMER.cs4r"
$offdelim
/;

*** load GDP data
table f_gdp(tall,all_regi,all_GDPpopScen)        "GDP PPP data"
$ondelim
$include "./core/input/f_gdp.cs3r"
$offdelim
;
pm_gdp(tall,all_regi) = f_gdp(tall,all_regi,"%cm_GDPpopScen%") * pm_shPPPMER(all_regi) / 1000000;  !! rescale from million US$ to trillion US$

*** load level of development based on GDP PPP per capita: 0 is low income, 1 is high income.
*** Values in 2020 SSP2: SSA=0.1745, IND=0.3686, OAS=0.5136, MEA=0.6568, REF=0.836, LAM=0.8763, NEU=0.9962, EUR=1, CAZ=1, CHA=1, JPN=1, USA=1
table f_developmentState(tall,all_regi,all_GDPpopScen) "level of development based on GDP PPP per capita"
$ondelim
$include "./core/input/f_developmentState.cs3r"
$offdelim
;
pm_developmentState(tall,all_regi) = f_developmentState(tall,all_regi,"%cm_GDPpopScen%");

*** Load information from BAU run
Execute_Loadpoint 'input'      vm_cesIO, vm_invMacro;

pm_gdp_gdx(ttot,regi)    = vm_cesIO.l(ttot,regi,"inco");
p_inv_gdx(ttot,regi)     = vm_invMacro.l(ttot,regi,"kap");

*------------------------------------------------------------------------------------
*------------------------------------------------------------------------------------
***                                ESM
*------------------------------------------------------------------------------------
*------------------------------------------------------------------------------------

*** initialize upper and lower bound to FE share parameters as zero (this will leave any FE share bounds non-activated)
*** please set FE share bounds by modying this parameter in the sectormodules, e.g. 36_buildings and 37_industry datainput files
pm_shfe_up(ttot,regi,entyFe,sector)=0;
pm_shfe_lo(ttot,regi,entyFe,sector)=0;
pm_shGasLiq_fe_up(ttot,regi,sector)=0;
pm_shGasLiq_fe_lo(ttot,regi,sector)=0;

*** initializing energy service capital
pm_esCapCost(tall,all_regi,all_teEs) = 0;


*------------------------------------------------------------------------------------
***          Technology data input read-in and manipulation    START
*------------------------------------------------------------------------------------
*** In module 5 there are more cost manipulation after initial capacities are calculated,
*** be aware those can overwrite your technology values for policy runs if you set them here in the core
***---------------------------------------------------------------------------
*** Reading in and initializing global and regional data
***---------------------------------------------------------------------------

table fm_dataglob(char,all_te)  "Energy and CDR technology characteristics: investment costs, O&M costs, efficiency, learning rates ..."
$include "./core/input/generisdata_tech.prn"
$include "./core/input/generisdata_trade.prn"
;

*** generisdata_tech is in $2015. Needs to be converted to $2017
fm_dataglob("inco0",te)        = sm_D2015_2_D2017 * fm_dataglob("inco0",te);
fm_dataglob("floorcost",te)    = sm_D2015_2_D2017 * fm_dataglob("floorcost",te);
fm_dataglob("omv",te)          = sm_D2015_2_D2017 * fm_dataglob("omv",te);

***---------------------------------------------------------------------------
*** POSTED data (https://github.com/pik-piam/posted), written by
*** scripts/input/techdata/create_input.py. Every (char,te) in it replaces its generisdata_tech.prn
*** value, in the units of that file (costs in USD[2017]). To add one, extend
*** QUERIES in scripts/input/techdata/content.py and regenerate the csv.
***---------------------------------------------------------------------------
parameter f_techdata(char,all_te) "technology characteristics from POSTED, global medians across sources, replaces generisdata_tech.prn values [unit as in generisdata_tech.prn]"
/
$ondelim
$include "./core/input/f_techdata.csv"
$offdelim
/
;

*** record the replaced generisdata values for the .lst, then overwrite
*** f_techdata uses EPS instead of 0 to make sure overwrites happen only where data is present
p_dataglobPrn(char,te) $ f_techdata(char,te) = fm_dataglob(char,te);
fm_dataglob(char,te)   $ f_techdata(char,te) = f_techdata(char,te);
display "fm_dataglob values replaced by POSTED, before (p_dataglobPrn) and after (f_techdata), USD2017",
        p_dataglobPrn, f_techdata;

*** TODO: merge all grid types into one
fm_dataglob(char,teGrid) = fm_dataglob(char,"gridwindon");


parameter p_inco0(ttot,all_regi,all_te)     "regionalized technology costs Unit: USD$/kW"
/
$ondelim
$include "./core/input/p_inco0.cs4r"
$offdelim
/
;

***---------------------------------------------------------------------------
*** Biochar parametrization variation
***---------------------------------------------------------------------------
fm_dataglob("learn", te)$(sameAs(te, "biopyronly") OR sameAs(te, "biopyrhe") OR
                          sameAs(te, "biopyrchp")) = %c_BCLearning%;

***---------------------------------------------------------------------------
*** General overwrites of investment costs
***---------------------------------------------------------------------------

*** prepare coalchp for regionalization
p_inco0(ttot, regi, "coalchp") = 1.3 * p_inco0(ttot, regi, "pc");

*** nuclear and coal China overwrites to be removed when new IEA 2025 data is merged
*** recent nuclear power overnight costs in China based on
*** https://anthropoceneinstitute.com/research/china-nuclear-costs/ -> report 2600$/kW including 14% financing cost to be substracted to get overnight costs
*** and Liu et al. (2025), https://doi.org/10.1038/d41586-025-02341-z
p_inco0("2015", "CHA", "tnrs") = 2230;
p_inco0("2020", "CHA", "tnrs") = 2230;
*** overnight costs of ultra-supercritical coal power in China from Zhang & Chen (2022)
*** https://doi.org/10.1038/s41467-021-27671-0, supplementary table 3
p_inco0("2015", "CHA", "pc") = 550;
p_inco0("2020", "CHA", "pc") = 550;



***---------------------------------------------------------------------------
*** SSP-dependent technology assumptions
***---------------------------------------------------------------------------

$ifthen.c_techAssumptScen "%c_techAssumptScen%" == "SSP1"
*** hampers technologies with CCS or FT
*** TODO: add industry ccs technologies bfcc and idrcc
    loop(te $ (teCCS(te) or teFischerTropsch(te) or teccsinje(te)),  !! DKX: assumptions correct?
        fm_dataglob("inco0",te) =        1.3 * fm_dataglob("inco0",te);
    );
*** hampers nuclear a lot
    fm_dataglob("inco0","tnrs") =        1.3 * fm_dataglob("inco0","tnrs");
*** favours transmission for non-ICE vehicules
    fm_dataglob("inco0",te) $ (sameas(te,"tdelt") or sameas(te,"tdh2t")) = 0.7 * fm_dataglob("inco0",te);
*** favours VRE and electricity storage
    fm_dataglob("learn",teVRE) =         1.1 * fm_dataglob("learn",teVRE);
    fm_dataglob("floorcost","spv") =     0.1 * fm_dataglob("floorcost","spv");
    fm_dataglob("floorcost","csp") =     0.8 * fm_dataglob("floorcost","csp");
*** because of the interaction of learn rates with floor costs, it is not possible to simply apply multiplicative factors. These 
*** values need to be set by hand!
    fm_dataglob("learn","windon")     =  0.17;  !! these values make 2100 wind onshore costs ~0.8 times those seen in SSP2 at the same cumCap
    fm_dataglob("floorcost","windon") =  200;
    fm_dataglob("learn","windoff")    =  0.16; !! these values make 2100 wind offshore costs ~0.8 times those seen in SSP2 at the same cumCap
    fm_dataglob("floorcost","windoff") = 400; 
    fm_dataglob("inco0",teStor) =        0.7 * fm_dataglob("inco0",teStor); 
    fm_dataglob("floorcost",teStor) =    0.7 * fm_dataglob("floorcost",teStor);


$elseif.c_techAssumptScen "%c_techAssumptScen%" == "SSP3"
*** favours basic fossil technologies, reduce efficiency and maintenance costs
    loop(te(teFosNoCCS) $ (not teFischerTropsch(te)),
        fm_dataglob("inco0",te) =        0.8 * fm_dataglob("inco0",te);
        fm_dataglob("eta",te) =          0.9 * fm_dataglob("eta",te);
        fm_dataglob("omf",te) =          2/3 * fm_dataglob("omf",te);
    );
*** hampers nuclear
    fm_dataglob("inco0","tnrs") =        1.3 * fm_dataglob("inco0","tnrs");
*** hampers transmission for non-ICE vehicules
    fm_dataglob("inco0",te) $ (sameas(te,"tdelt") or sameas(te,"tdh2t")) = 2 * fm_dataglob("inco0",te);
*** hampers VRE a lot, and electricity storage
    fm_dataglob("learn",teVRE) $ (not sameas(teVRE,"spv")) = 0.5 * fm_dataglob("learn",teVRE);
    fm_dataglob("learn","spv") =         0.8 * fm_dataglob("learn","spv");
    fm_dataglob("floorcost","spv") =     8   * fm_dataglob("floorcost","spv");
    fm_dataglob("floorcost","csp") =     1.6 * fm_dataglob("floorcost","csp");
*** RP: because of the interaction of learn rates with floor costs, it is not possible to simply apply multiplicative factors. These 
*** values need to be set by hand!
    fm_dataglob("learn","windon")     =  0.17;  !! these values make 2100 wind onshore costs ~2 times those seen in SSP2 at the same cumCap
    fm_dataglob("floorcost","windon") =  1500;
    fm_dataglob("learn","windoff")    =  0.16; !! these values make 2100 wind offshore costs ~2 times those seen in SSP2 at the same cumCap
    fm_dataglob("floorcost","windoff") = 2000; 

    fm_dataglob("inco0",teStor) =        2   * fm_dataglob("inco0",teStor); 
    fm_dataglob("floorcost",teStor) =    2   * fm_dataglob("floorcost",teStor); 


$elseif.c_techAssumptScen "%c_techAssumptScen%" == "SSP5"
*** favours technologies with CCS or FT
    loop(te $ (teCCS(te) or teFischerTropsch(te) or teccsinje(te)), !! DKX: assumptions correct?
        fm_dataglob("inco0",te) =        0.9 * fm_dataglob("inco0",te);
    );
*** hampers nuclear
    fm_dataglob("inco0","tnrs") =        1.3 * fm_dataglob("inco0","tnrs");
*** hampers VRE and electricity storage
    fm_dataglob("learn",teVRE) =         0.8 * fm_dataglob("learn",teVRE);
    fm_dataglob("floorcost","spv") =     3   * fm_dataglob("floorcost","spv");
    fm_dataglob("floorcost","csp") =     1.3 * fm_dataglob("floorcost","csp");
*** because of the interaction of learn rates with floor costs, it is not possible to simply apply multiplicative factors. These 
*** values need to be set by hand!
    fm_dataglob("learn","windon")     =  0.17;  !! these values make 2100 wind onshore costs ~1.5 times those seen in SSP2 at the same cumCap
    fm_dataglob("floorcost","windon") =  1000;
    fm_dataglob("learn","windoff")    =  0.16; !! these values make 2100 wind offshore costs ~1.5 times those seen in SSP2 at the same cumCap
    fm_dataglob("floorcost","windoff") = 1400; 
    fm_dataglob("inco0",teStor) =        2   * fm_dataglob("inco0",teStor); 
    fm_dataglob("floorcost",teStor) =    2   * fm_dataglob("floorcost",teStor); 


$endif.c_techAssumptScen



***---------------------------------------------------------------------------
*** Other technological assumptions (VRE, CCS...)
***---------------------------------------------------------------------------
*** cm_ccsinjeCost cost scenarios
*** Warning: it applies absolute values; only use it in combination with default c_techAssumptScen SSP2. 
*** low estimate: ccsinjeon cost prior to 03/2024; i.e. ~11 USD/tCO2 in 2025, decreasing to ~7.5USD/tCO2 as of 2035
$if "%cm_ccsinjeCost%" == "low" fm_dataglob("tech_stat","ccsinjeon") = 2;
$if "%cm_ccsinjeCost%" == "low" fm_dataglob("inco0","ccsinjeon") = 220;  
$if "%cm_ccsinjeCost%" == "low" fm_dataglob("constrTme","ccsinjeon") = 0;
$if "%cm_ccsinjeCost%" == "low" fm_dataglob("tech_stat","ccsinjeoff") = 2;      !! DKX: assumptions
$if "%cm_ccsinjeCost%" == "low" fm_dataglob("inco0","ccsinjeoff") = 330;        !! DKX: assumptions
$if "%cm_ccsinjeCost%" == "low" fm_dataglob("constrTme","ccsinjeoff") = 0;      !! DKX: assumptions
*** high estimate: ~20USD/tCO2 (constant), assuming upper end of storage cost and long transport distances
$if "%cm_ccsinjeCost%" == "high" fm_dataglob("inco0","ccsinjeon")  = 550;
$if "%cm_ccsinjeCost%" == "high" fm_dataglob("inco0","ccsinjeoff") = 825;       !! DKX: assumptions


*** cm_VRE_supply_assumptions: Modify learning and floor costs for electricity storage and production of VRE
if (cm_VRE_supply_assumptions > 0,
    if (cm_VRE_supply_assumptions eq 1, p_VRE_assumption_factor = 0.9); !! optimistic assumptions
    if (cm_VRE_supply_assumptions eq 2, p_VRE_assumption_factor = 1.1); !! pessimistic assumptions
    if (cm_VRE_supply_assumptions eq 3, p_VRE_assumption_factor = 1.3); !! very pessimistic assumptions
    fm_dataglob("learn",teVRE) =  1 / p_VRE_assumption_factor * fm_dataglob("learn",teVRE);
    fm_dataglob("learn",teStor) = 1 / p_VRE_assumption_factor * fm_dataglob("learn",teStor);
    fm_dataglob("inco0",teStor) =     p_VRE_assumption_factor * fm_dataglob("inco0",teStor); 
    fm_dataglob("floorcost",teStor) = p_VRE_assumption_factor * fm_dataglob("floorcost",teStor);
);

*** Overwrite default technology cost parameter values based on specific scenario configs
$ifthen.cm_incolearn not "%cm_incolearn%" == "off"
    parameter p_new_incolearn(all_te) "value to overwrite incolearn parameters" / %cm_incolearn% /;
    fm_dataglob("floorcost",te) $ p_new_incolearn(te) = fm_dataglob("inco0",te) - p_new_incolearn(te);
$endif.cm_incolearn

$if not "%cm_inco0Factor%" == "off"     parameter p_new_inco0Factor(all_te) / %cm_inco0Factor% /;
$if not "%cm_inco0Factor%" == "off"               fm_dataglob("inco0",te)$p_new_inco0Factor(te) = p_new_inco0Factor(te) * fm_dataglob("inco0",te);
$if not "%cm_learnRate%" == "off"       parameter p_new_learnRate(all_te) / %cm_learnRate% /;
$if not "%cm_learnRate%" == "off"                 fm_dataglob("learn",te)$p_new_learnRate(te) = p_new_learnRate(te);
$if not "%cm_inco0RegiFactor%" == "off" parameter p_new_inco0RegiFactor(all_te) / %cm_inco0RegiFactor% /;
$if not "%cm_inco0RegiFactor%" == "off"           p_inco0(ttot,regi,te)$(p_inco0(ttot,regi,te) and p_new_inco0RegiFactor(te)) = p_new_inco0RegiFactor(te) * p_inco0(ttot,regi,te);


***---------------------------------------------------------------------------
*** Unit uniformisation
***---------------------------------------------------------------------------

*** adjust costs for oae from USD/GtCaO to USD/GtC
fm_dataglob("inco0", "oae_ng") = fm_dataglob("inco0", "oae_ng") / (cm_33_OAE_eff / sm_c_2_co2);
fm_dataglob("inco0", "oae_el") = fm_dataglob("inco0", "oae_el") / (cm_33_OAE_eff / sm_c_2_co2);

*** convert inco0, floorcost and omv to REMIND units by applying a factor 0.001
***   category          energy technology   ccs technology    process-based industry            weathering
***   input data unit   $/kW                $/(tC/a)          $/(t/a)                         $/(t rock/a)
***   REMIND unit       T$/TW               T$/(GtC/a)        T$/(Gt/a)                       T$/(Gt rock/a)
fm_dataglob("inco0",te)        = s_DpKW_2_TDpTW   * fm_dataglob("inco0",te);
fm_dataglob("floorcost",te)    = s_DpKW_2_TDpTW   * fm_dataglob("floorcost",te);
fm_dataglob("omv",te)          = s_DpKWa_2_TDpTWa * fm_dataglob("omv",te);
p_inco0(ttot,regi,te)          = s_DpKW_2_TDpTW   * p_inco0(ttot,regi,te);


***---------------------------------------------------------------------------
*** Data checks
***---------------------------------------------------------------------------
file error_dataInput;

*** ensure that cost of energy technology is higher with CCS than without
loop(te2teCCS(te,teCCS) $ (fm_dataglob("inco0",teCCS) < fm_dataglob("inco0",te)),
    put error_dataInput te.tl, fm_dataglob("inco0",te) /;
    put error_dataInput teCCS.tl, fm_dataglob("inco0",teCCS) / /;

    display "Investment cost lower with CCS than without. See details in file error_dataInput.put";
    fm_dataglob("inco0",teCCS) = fm_dataglob("inco0",te) * 1.01; !! make CCS version at least 1% more expensive
***    abort "Error: Investment cost lower with CCS than without. See details in file error_dataInput.put", fm_dataglob;
);
putclose;

display fm_dataglob;


*** --------------------------------------------------------------------------------
*** Regionalize technology investment cost data
*** -------------------------------------------------------------------------------

*** initialize regionalized data using global data
pm_data(all_regi,char,te) = fm_dataglob(char,te);

*** Initial investment costs differentiated by region:
pm_data(regi,"inco0",teRegTechCosts(te)) = p_inco0("2015",regi,te);
pm_data(regi,"inco0","spv") = p_inco0("2020",regi,"spv");

*** Initial capacity differentiated by region:
Execute_Loadpoint 'input' p_capCum = vm_capCum.l; !! read vm_capCum(t0,regi,teLearn) from input.gdx


*** =============== Regional risk premium during building time ====================
parameter p_risk_premium_constr(all_regi) "risk premium during construction time. Use same values as pm_risk_premium used in module 23_capital markets"
*RP* 2 parameters needed because pm_risk_premium is set to 0 in module 23 realization perfect".
/
$ondelim
$include "./core/input/pm_risk_premium.cs4r"
$offdelim
/;

*** remove additional financing costs for China as energy technologies in China often receive cheap state loans / guarantees
*** for nuclear see e.g. Liu et al. (2025), https://www.nature.com/articles/d41586-025-02341-z
*** TODO: shift this overwrite into input data
p_risk_premium_constr("CHA") = 0;

*** calculate turnkey costs, which are the sum of the overnight costs and the "interest during construction” (IDC)
loop(te $ (fm_dataglob("constrTme",te) > 0),
  p_tkpremused(regi,te) = 1 / fm_dataglob("constrTme",te)
    * sum(integ $ (integ.val <= fm_dataglob("constrTme",te)),
                              (1
                                  + 0.02 / pm_ies(regi) !! intertemporal elasticity of substitution
                                  + pm_prtp(regi) !! pure rate of time preference
                                  + p_risk_premium_constr(regi) !! also use regionalised financing costs
*** nuclear sees 3% higher interest rates during construction time due to higher construction time risk
*** see "The economic future of nuclear power - A study conducted at The University of Chicago" (2004)
*** not for China however, see https://www.nature.com/articles/d41586-025-02341-z
                                  + 0.03 $ (sameas(te,"tnrs") and not sameas(regi,"CHA"))
                              ) ** (integ.val - 0.5) - 1
    );
);

display p_tkpremused;

*** modify regionalized cost data using cost premium during construction time
pm_data(regi,"inco0",te)     = (1 + p_tkpremused(regi,te) ) * pm_data(regi,"inco0",te);
pm_data(regi,"floorcost",te) = (1 + p_tkpremused(regi,te) ) * pm_data(regi,"floorcost",te);
p_inco0(ttot,regi,teRegTechCosts) = (1 + p_tkpremused(regi,teRegTechCosts) ) * p_inco0(ttot,regi,teRegTechCosts);

*** take region average p_tkpremused for global convergence price
fm_dataglob("inco0",te)      = (1 + sum(regi, p_tkpremused(regi,te)) / card(regi)) * fm_dataglob("inco0",te);
fm_dataglob("floorcost",te)  = (1 + sum(regi, p_tkpremused(regi,te)) / card(regi)) * fm_dataglob("floorcost",te);


*** ====================== floor cost scenarios ===========================
$ifthen.floorscen not %cm_floorCostScen% == "uniform"
*** report old floor costs pre manipulation in non-default scenario
  p_oldFloorCostdata(regi,teLearn(te)) = pm_data(regi,"floorcost",te);
  display p_oldFloorCostdata;
$endif.floorscen

$ifthen.floorscen %cm_floorCostScen% == "pricestruc"
*' Floor costs based on current price structure: for selected technologie, floor cost follows the historical price structure across regions.
*' The rescaling is relative to global average investment costs: if a region has twice higher costs than average at historical time steps
*' then it will also have a twice higher floor cost.
  pm_data(regi,"floorcost",te) $ (teRegTechCosts(te) and teLearn(te)) =
      fm_dataglob("floorcost",te) * p_inco0("2015",regi,te)
    / (sum(regi2, p_inco0("2015",regi2,te)) / card(regi2));
  pm_data(regi,"floorcost",te) $ sameAs(te, "spv") =
      fm_dataglob("floorcost",te) * p_inco0("2020",regi,te)
    / (sum(regi2, p_inco0("2020",regi2,te)) / card(regi2));

$elseif.floorscen %cm_floorCostScen% == "gdpBased"
*' Floor costs for learning technologies based on GDP MER per capita in 2050 (see calculation below):
*'   - regions with average GDP have multiplier 1
*'   - regions with infinitely low GDP have multiplier 0.5
*'   - regions with infinitely high GDP have multiplier 1.5
*' Compute GDP MER per capita in 2050 per region and the population-weighted global average [$/capita]
  p_floorcostRef(regi) = pm_gdp("2050",regi) / pm_pop("2050",regi) * 1000;
  p_floorcostRef_world = sum(regi, pm_gdp("2050",regi)) / sum(regi, pm_pop("2050",regi)) * 1000;
*' As CHA is a leader in novel technologies, we assume a floorcost that corresponds to countries with half its actual GDP/cap
  p_floorcostRef(regi) $ (sameas(regi,"CHA")) = p_floorcostRef(regi) / 2;

*' Apply sigmoid function (see shape on https://www.desmos.com/calculator/rbcjeoulgk):
*' floor cost = standard floor cost  * (0.5 + 1 / (1 + exp(4 * (2050 global GDPpCap  / 2050 regional GDPpCap - 1))))
  pm_data(regi,"floorcost",teLearn(te)) =
        pm_data(regi,"floorcost",te) * (0.5 + 1 / (1 + exp(4 * (p_floorcostRef_world / p_floorcostRef(regi) - 1))));
$endif.floorscen


*** -------------------------------------------------------------------------------
*** Calculate learning parameters
*** See equations.gms for documentation of learning equations and floor costs
*** -------------------------------------------------------------------------------

*** our learning implementation fails if floorcost >= inco0 or even if it is too close to inco0
*** 0.8 gives a good safety margin
pm_data(regi,"floorcost",teLearn) = min(pm_data(regi,"floorcost",teLearn), 0.8 * pm_data(regi,"inco0",teLearn));
fm_dataglob("floorcost",teLearn) = min(fm_dataglob("floorcost",teLearn), 0.8 * fm_dataglob("inco0",teLearn));

loop(teLearn(te),
*** calculate default learnable costs for learning technologies
  p_learnDeltaGlob(te)  = fm_dataglob("inco0",te)  - fm_dataglob("floorcost",te);
  p_learnDeltaRegi(regi,te) = pm_data(regi,"inco0",te) - pm_data(regi,"floorcost",te);

*** global parameters: calculation for global level, that regional values can gradually converge to
*** b' = \frac{I_0}{I_0 - F} b = \frac{I_0}{I_0 - F} \log_2(1-\lambda)
  p_learnExpGlob(te) = fm_dataglob("inco0",te) / p_learnDeltaGlob(te) * log(1 - fm_dataglob("learn",te)) / log(2);
*** a' = \frac{I_0 - F}{C_0^{b'}}
  p_learnMultGlob(te) = p_learnDeltaGlob(te) / (sum((ttot, regi2)$(ttot.val = fm_dataglob("inco0year",te)), p_capCum(ttot,regi2,te)) ** p_learnExpGlob(te));
*** regional parameters
  p_learnExpRegi(regi, te) = pm_data(regi,"inco0",te) / p_learnDeltaRegi(regi,te) * log(1 - pm_data(regi,"learn",te)) / log(2);

*** regional uses different years than global data
  p_learnMultRegi(regi, te) = p_learnDeltaRegi(regi,te) / (sum((ttot, regi2)$(ttot.val = fm_dataglob("inco0year",te)), p_capCum(ttot,regi2,te)) ** p_learnExpRegi(regi, te));
);
p_learnMultRegi(regi, "spv") = p_learnDeltaRegi(regi,"spv") / sum(regi2,p_capCum("2020",regi2,"spv")) ** p_learnExpRegi(regi, "spv");
p_learnMultRegi(regi, "windon") = p_learnDeltaRegi(regi,"windon") / sum(regi2,p_capCum("2015",regi2,"windon")) ** p_learnExpRegi(regi, "windon");
p_learnMultRegi(regi, "windoff") = p_learnDeltaRegi(regi,"windoff") / sum(regi2,p_capCum("2015",regi2,"windoff")) ** p_learnExpRegi(regi, "windoff");
p_learnMultRegi(regi, "csp") = p_learnDeltaRegi(regi,"csp") / sum(regi2,p_capCum("2015",regi2,"csp")) ** p_learnExpRegi(regi, "csp");


*** =================== Markup for advanced technologies ========================
table p_costMarkupAdvTech(s_statusTe,tall) "Multiplicative investment cost markup for early time periods (until 2030) on advanced technologies (CCS, Hydrogen) that are not modeled through endogenous learning"
$include "./core/input/p_costMarkupAdvTech.prn"
;

*** add mark-up cost for tech_stat 4 and 5 technologies as for tech_stat 3 technologies in first years
p_costMarkupAdvTech("4",ttot) = p_costMarkupAdvTech("3",ttot);
p_costMarkupAdvTech("5",ttot) = p_costMarkupAdvTech("3",ttot);

loop(teNoLearn(te),
  pm_inco0_t(ttot,regi,te) = pm_data(regi,"inco0",te);
  loop(s_statusTe $ (s_statusTe.val = fm_dataglob("tech_stat",te)),
    pm_inco0_t(ttot,regi,te) $ (ttot.val >= 2005 and ttot.val <= 2030)
      = p_costMarkupAdvTech(s_statusTe,ttot) * pm_inco0_t(ttot,regi,te);
  );
);

display pm_inco0_t;


*** ============== Convergence of non-learning technologies costs ===================

parameter p_chinaConvergence(all_te) "convergence level of investment costs for China [T$/TW]";

*** for 2015-2020, use differentiated costs when available for a specific non-learning technology
loop(te $ (teNoLearn(te) and teRegTechCosts(te)),
  pm_inco0_t(ttot,regi,te) $ (ttot.val >= 2015 and ttot.val <= 2020) = p_inco0(ttot,regi,te);

*** from 2025 to c_teNoLearnConvEndYr, apply linear convergence of investment costs so that
*** all regions converge and stabilise at the technology cost data given in generisdata_tech.prn
  pm_inco0_t(ttot,regi,te) $ (ttot.val > 2020)
      = macro_clamped_interpolate(ttot.val, 2020, c_teNoLearnConvEndYr, p_inco0("2020",regi,te), fm_dataglob("inco0",te));
*** assume that China continues to have lower costs in the long-term for technologies that increase costs over time (e.g. nuclear, coal power)
*** converging to 50% of the cost level between current Chinese costs and long-term global level
  p_chinaConvergence(te) = min(0.5 * (fm_dataglob("inco0",te) + p_inco0("2020","CHA",te)), fm_dataglob("inco0",te));
  pm_inco0_t(ttot,"CHA",te) $ (ttot.val > 2020)
      = macro_clamped_interpolate(ttot.val, 2020, c_teNoLearnConvEndYr, p_inco0("2020","CHA",te), p_chinaConvergence(te));
);



*------------------------------------------------------------------------------------
***          Technology data input read-in and manipulation    END
*------------------------------------------------------------------------------------
*** Note: in modules/05_initialCap/on/preloop.gms, there are additional adjustment to investment
*** cost in the near term due to calibration of historical energy conversion efficiencies based on
*** initial capacities
*------------------------------------------------------------------------------------

*** Determine CCS injection rates
*** for c_ccsinjecratescen =0 the storing variable vm_co2CCS will be fixed to 0 in bounds.gms, the sm_ccsinjecrate=0 will cause a division by 0 error in the 21_tax module
s_ccsinjecrate = 0.005
if (c_ccsinjecratescen eq 2, s_ccsinjecrate = s_ccsinjecrate *   0.50 ); !! Lower estimate
if (c_ccsinjecratescen eq 3, s_ccsinjecrate = s_ccsinjecrate *   1.50 ); !! Upper estimate
if (c_ccsinjecratescen eq 4, s_ccsinjecrate = s_ccsinjecrate * 200    ); !! remove flow constraint for DAC runs
if (c_ccsinjecratescen eq 5, s_ccsinjecrate = s_ccsinjecrate *   0.20 ); !! sustainable estimate
if (c_ccsinjecratescen eq 6, s_ccsinjecrate = s_ccsinjecrate *   0.44 ); !! Intermediate estimate
pm_ccsinjecrate(regi) = s_ccsinjecrate;

*** OR: overwrite with regional values of ccs injection rate
$ifthen.c_ccsinjecrateRegi not "%c_ccsinjecrateRegi%" == "off"
Parameter p_extRegiccsinjecrateRegi(ext_regi) "Regional CCS injection rate factor. 1/a. (extended regions)" / %c_ccsinjecrateRegi% /;
loop((ext_regi)$p_extRegiccsinjecrateRegi(ext_regi),
  pm_ccsinjecrate(regi)$(regi_groupExt(ext_regi,regi)) = p_extRegiccsinjecrateRegi(ext_regi);
);
;
$endif.c_ccsinjecrateRegi

parameter pm_share_ind_fesos(tall,all_regi)              "Share of coal solids (coaltr) used in the industry (rest is residential)"
/
$ondelim
$include "./core/input/p_share_ind_fesos.cs4r"
$offdelim
/;

parameter pm_share_ind_fesos_bio(tall,all_regi)           "Share of biomass solids (biotr) used in the industry (rest is residential)"
/
$ondelim
$include "./core/input/p_share_ind_fesos_bio.cs4r"
$offdelim
/;


table f_dataetaglob(tall,all_te)                      "global eta data"
$include "./core/input/generisdata_varying_eta.prn"
;


***---------------------------------------------------------------------------
*** Import and set regional data
***---------------------------------------------------------------------------

*NB* include data and parameters for upper bounds on fossil fuel transport
parameter f_IO_trade(tall,all_regi,all_enty,char)        "Energy trade bounds based on IEA data"
/
$offlisting
$ondelim
$include "./core/input/f_IO_trade.cs4r"
$offdelim
$onlisting
/;
pm_IO_trade(ttot,regi,enty,char) = f_IO_trade(ttot,regi,enty,char) * sm_EJ_2_TWa;

*** use scaled data for export to guarantee net trade = 0 for each traded good
loop(tradePe,
    loop(ttot,
       if(sum(regi2, pm_IO_trade(ttot,regi2,tradePe,"Xport")) ne 0,
            pm_IO_trade(ttot,regi,tradePe,"Xport") = pm_IO_trade(ttot,regi,tradePe,"Xport") * sum(regi2, pm_IO_trade(ttot,regi2,tradePe,"Mport")) / sum(regi2, pm_IO_trade(ttot,regi2,tradePe,"Xport"));
       );
    );
);
display pm_IO_trade;

*** historical installed capacity
$Offlisting
table   pm_histCap(tall,all_regi,all_te) "historical installed capacity (TW)"
$ondelim
$include "./core/input/pm_histCap.cs3r"
$offdelim
;
$Onlisting

*** renewable historical capacity should only increase as it cannot retire
pm_histCap("2020",regi,teReNoBio) = max(pm_histCap("2015",regi,teReNoBio), pm_histCap("2020",regi,teReNoBio));
pm_histCap("2025",regi,teReNoBio) = max(pm_histCap("2020",regi,teReNoBio), pm_histCap("2025",regi,teReNoBio));

*** calculate historic capacity additions
pm_delta_histCap(ttot,regi,te) = pm_histCap(ttot,regi,te) - pm_histCap(ttot-1,regi,te);

*** historical PE installed capacity
table p_PE_histCap(tall,all_regi,all_enty,all_enty) "historical installed capacity (TW)"
$ondelim
$include "./core/input/p_PE_histCap.cs3r"
$offdelim
;

*** historical secondary energy production
table p_histProdSe(tall,all_regi,all_enty,all_te) "historical installed production/generation (TWa)"
$ondelim
$include "./core/input/p_histProdSe.cs3r"
$offdelim
;
p_histProdSe(tall,regi,entySe,te) = p_histProdSe(tall,regi,entySe,te) / sm_TWa_2_TWh;
p_histProdSeGrowthRate(tall,regi,entySe,te)$p_histProdSe(tall-1,regi,entySe,te) = ( p_histProdSe(tall,regi,entySe,te) - p_histProdSe(tall-1,regi,entySe,te) ) / p_histProdSe(tall-1,regi,entySe,te);
p_maxhistProdSeGrowthRate(regi,entySe,te) = smax(tall, p_histProdSeGrowthRate(tall,regi,entySe,te)$ (tall.val >= 2019 and tall.val <= 2024));

*** installed capacity availability
$Offlisting
table   f_cf(tall,all_regi,all_te) "installed capacity availability"
$ondelim
$include "./core/input/f_cf.cs3r"
$offdelim
;
$Onlisting

pm_cf(ttot,regi,te) =  f_cf(ttot,regi,te);
***pm_cf(ttot,regi,"h2turbVRE") = 0.15;
*** short-term fix for new synfuel td technologies
pm_cf(ttot,regi,"tdsyngas") = 0.65;
pm_cf(ttot,regi,"tdsynhos") = 0.6;
pm_cf(ttot,regi,"tdsynpet") = 0.7;
pm_cf(ttot,regi,"tdsyndie") = 0.7;
*** eternal short-term fix for process-based industry
pm_cf(ttot,regi,"bf") = 0.8;
pm_cf(ttot,regi,"eaf") = 0.8;
pm_cf(ttot,regi,"bof") = 0.8;
pm_cf(ttot,regi,"idr") = 0.8;
pm_cf(ttot,regi,"idrcc") = 1.0; !! capex is derived from numbers per ton of CO2, where cf = 1 is assumed in conversion
pm_cf(ttot,regi,"bfcc") = 1.0;   !! capex is derived from numbers per ton of CO2, where cf = 1 is assumed in conversion

*RP* phasing down the ngt cf to "peak load" cf of 5%
pm_cf(ttot,regi,"ngt")$(ttot.val eq 2025) = 0.9 * pm_cf(ttot,regi,"ngt");
pm_cf(ttot,regi,"ngt")$(ttot.val eq 2030) = 0.8 * pm_cf(ttot,regi,"ngt");
pm_cf(ttot,regi,"ngt")$(ttot.val eq 2035) = 0.7 * pm_cf(ttot,regi,"ngt");
pm_cf(ttot,regi,"ngt")$(ttot.val ge 2040) = 0.6 * pm_cf(ttot,regi,"ngt");


*** assume that standard coal power plants also go in peak load mode over time as VRE share increases
pm_cf(ttot,regi,"pc")$(ttot.val eq 2035) = 0.9 * pm_cf(ttot,regi,"pc");
pm_cf(ttot,regi,"pc")$(ttot.val eq 2040) = 0.8 * pm_cf(ttot,regi,"pc");
pm_cf(ttot,regi,"pc")$(ttot.val eq 2045) = 0.7 * pm_cf(ttot,regi,"pc");
pm_cf(ttot,regi,"pc")$(ttot.val ge 2050) = 0.5 * pm_cf(ttot,regi,"pc");

*** modify short-term coal capacity factor for China based on latest 2025 EMBER data 
*** (https://ember-energy.org/data/yearly-electricity-data/)
*** and assumption that quite some renewables + coal over-capacity will be built until 2030, so coal power CF goes down
pm_cf("2025",regi,"pc")$( sameas(regi,"CHA")) = 0.55;
pm_cf("2030",regi,"pc")$( sameas(regi,"CHA")) = 0.48;


*RP* set H2 turbines to the same CF values
pm_cf(ttot,regi,"h2turb")$(ttot.val ge 2025) = pm_cf(ttot,regi,"ngt");
pm_cf(ttot,regi,"h2turbVRE")$(ttot.val ge 2025) = pm_cf(ttot,regi,"ngt");

*** FS: set CF of additional t&d H2 for buildings and industry to t&d H2 stationary value
pm_cf(ttot,regi,"tdh2b") = pm_cf(ttot,regi,"tdh2s");
pm_cf(ttot,regi,"tdh2i") = pm_cf(ttot,regi,"tdh2s");

*** Region- and tech-specific early retirement rates
loop(ext_regi$pm_extRegiEarlyRetiRate(ext_regi),
  pm_regiEarlyRetiRate(t,regi,teEarlyReti)$(regi_group(ext_regi,regi)) = pm_extRegiEarlyRetiRate(ext_regi);
);


*** for runs with all EU subregions (regionmapping21_EU21), increase early retirement rates for the EU regions
*** because the higher regional resolution already introduces more intertia to the phase-out dynamics
*** This increase of the parameter value between the two regional resolution actually makes H12 results better match EU21 results. 
*** The larger heterogeneity of the EU subregions means that the single-region version needs less flexibility to change at the 
*** same speed that the sum over the many regions can change.
*** check whether DEU, FRA, ENC, ESC, ESW, ECS all contained in regi set
if(       (sum(regi$sameas(regi,"DEU"),1) > 0)
      and (sum(regi$sameas(regi,"FRA"),1) > 0)
      and (sum(regi$sameas(regi,"ENC"),1) > 0)
      and (sum(regi$sameas(regi,"ESC"),1) > 0)
      and (sum(regi$sameas(regi,"ESW"),1) > 0)
      and (sum(regi$sameas(regi,"ECS"),1) > 0),
*** increase default early retirement rates by 2%/yr for EU subregions
  loop(regi$regi_group("EUR_regi",regi),
    pm_regiEarlyRetiRate(t,regi,teEarlyReti) = pm_regiEarlyRetiRate(t,regi,teEarlyReti) + 0.02
  );
);


*** Technology-specific adaptations of maximum allowed annual early retirement rates
*** increase early retirement for technologies that are old and should be phased out faster
pm_regiEarlyRetiRate(t,regi,"pc")      = 1.2 * pm_regiEarlyRetiRate(t,regi,"pc");       !! standard coal power plants, pc, are a relatively old technology that should be allowed to retire faster
*** reduce early retirement for technologies with additional characteristics that are difficult to represent in REMIND, eg. industries built around heating/CHP plants, or flexibility from ngt plants
pm_regiEarlyRetiRate(t,regi,"ngt")     = 0.3 * pm_regiEarlyRetiRate(t,regi,"ngt");      !! ngt should only be phased out very slowly, as they provide flexibility - which REMIND is not too good at capturing endogeneously
pm_regiEarlyRetiRate(t,regi,"gaschp")  = 0.7 * pm_regiEarlyRetiRate(t,regi,"gaschp");   !! chp should only be phased out slowly, as district heating networks/ industry uses are designed to a specific heat input
pm_regiEarlyRetiRate(t,regi,"coalchp") = 0.7 * pm_regiEarlyRetiRate(t,regi,"coalchp");  !! chp should only be phased out slowly, as district heating networks/ industry uses are designed to a specific heat input
pm_regiEarlyRetiRate(t,regi,"gashp")   = 0.5 * pm_regiEarlyRetiRate(t,regi,"gashp");    !! district heating plants should only be phased out slowly, as district heating networks/ industry uses are designed to a specific heat input
pm_regiEarlyRetiRate(t,regi,"coalhp")  = 0.5 * pm_regiEarlyRetiRate(t,regi,"coalhp");   !! district heating plants should only be phased out slowly, as district heating networks/ industry uses are designed to a specific heat input

pm_regiEarlyRetiRate(t,regi,"bf")   = 0.25 * pm_regiEarlyRetiRate(t,regi,"bf");          !! bf-bof plants should only be phased out slowly, as they are capital-intensive and typically operate as long as possible
pm_regiEarlyRetiRate(t,regi,"bof")  = 0.25 * pm_regiEarlyRetiRate(t,regi,"bof");         !! bf-bof plants should only be phased out slowly, as they are capital-intensive and typically operate as long as possible
pm_regiEarlyRetiRate(t,regi,"bfcc")   = 0.25 * pm_regiEarlyRetiRate(t,regi,"bfcc");      !! bf-bof plants should only be phased out slowly, as they are capital-intensive and typically operate as long as possible

pm_regiEarlyRetiRate(t,regi,"biohp")   = 0.25 * pm_regiEarlyRetiRate(t,regi,"biohp");   !! biomass technologies should only be phased-out slowly, case for their early retirement is shifting the allocation of biomass across technologies to optimize biogenic carbon capture/use
pm_regiEarlyRetiRate(t,regi,"biochp")  = 0.25 * pm_regiEarlyRetiRate(t,regi,"biochp");  !! biomass technologies should only be phased-out slowly, case for their early retirement is shifting the allocation of biomass across technologies to optimize biogenic carbon capture/use
pm_regiEarlyRetiRate(t,regi,"bioigcc") = 0.25 * pm_regiEarlyRetiRate(t,regi,"bioigcc"); !! biomass technologies should only be phased-out slowly, case for their early retirement is shifting the allocation of biomass across technologies to optimize biogenic carbon capture/use

$ifthen.tech_earlyreti not "%c_tech_earlyreti_rate%" == "off"
loop((ext_regi,te)$p_techEarlyRetiRate(ext_regi,te),
  pm_regiEarlyRetiRate(t,regi,te)$(regi_group(ext_regi,regi) and (t.val lt c_earlyRetiValidYr or sameas(ext_regi,"GLO"))) = p_techEarlyRetiRate(ext_regi,te);
);
$endif.tech_earlyreti


display pm_regiEarlyRetiRate;

***---------------------------------------------------------------------------
*** Calculate lifetime parameters (omeg and opTimeYr2te)
***---------------------------------------------------------------------------

*** FS: use lifetime of tdh2s for tdh2b and tdh2i technologies
*** which are only helper technologies for consistent H2 use in industry and buildings
pm_data(regi,"lifetime","tdh2i") = pm_data(regi,"lifetime","tdh2s");
pm_data(regi,"lifetime","tdh2b") = pm_data(regi,"lifetime","tdh2s");

*** Compute the depreciation of technologies over their lifetime
*' Technologies depreciate over their lifetime.
*' Their remaining capacity pm_omeg starts at 1 and decreases toward zero with a curve of exponent 4:
*' slow depreciation during the first half of the lifetime and faster during the second half.
*' The area under that curve (capacity * age) equals the average technical lifetime of the technology,
*' provided in generisdata_tech.prn.
*' There is still some non-zero capacity beyond the average lifetime, until the maximum lifetime pm_lifetime_max
*' (calculated from an integral as 5/4 times the average lifetime).
pm_lifetime_max(regi,te) = 5 / 4 * pm_data(regi,"lifetime",te);
pm_omeg(regi,opTimeYr,te) = max(0, 1 - ((opTimeYr.val - 0.5) / pm_lifetime_max(regi,te))**4);

*** Map each technology with its possible age
opTimeYr2te(te,opTimeYr) $ sum(regi $ (pm_omeg(regi,opTimeYr,te) > 0), 1) = yes;
*** Map each model timestep with the possible age of technologies 
tsu2opTimeYr(ttot,"1") = yes;
loop((ttot,ttot2) $ (ord(ttot2) le ord(ttot)),
  loop(opTimeYr $ (opTimeYr.val = pm_ttot_val(ttot) - pm_ttot_val(ttot2) + 1),
    tsu2opTimeYr(ttot,opTimeYr) =  yes;
  );
);

display pm_omeg, opTimeYr2te, tsu2opTimeYr;

*** In year ttot, a technology of age opTimeYr has seen pm_tsu2opTimeYr model timesteps
pm_tsu2opTimeYr(ttot,opTimeYr) $ tsu2opTimeYr(ttot,opTimeYr) =
  sum(opTimeYr2 $ (    ord(opTimeYr2) le ord(opTimeYr)
                   AND tsu2opTimeYr(ttot, opTimeYr2)),
    1);

display pm_tsu2opTimeYr;


*** Safety checks raising an error if:
loop(regi,
  loop(te,
***   - technology has zero life time (if pm_omeg is zero for the first time step)
    if(pm_omeg(regi,"1",te) eq 0,
      abort "Technology has zero lifetime", pm_omeg);
***   - lifetime of technology is longer than allowed by opTimeYr
    if(pm_lifetime_max(regi,te) > smax(opTimeYr, opTimeYr.val),
      abort "Technology has longer lifetime than allowed by opTimeYr", opTimeYr, pm_lifetime_max);
***   - technology has remaining capacity beyond its lifetime
    if(
      sum(opTimeYr $ (opTimeYr.val > smax(opTimeYr2te(te,opTimeYr2), opTimeYr2.val)),
        pm_omeg(regi,opTimeYr,te)
      ) > 0,
        abort "Technology has remaining capacity beyond its lifetime", opTimeYr2te, pm_omeg);
  );
);


*RP* calculate annuity of a technology
p_discountedLifetime(te) = sum(opTimeYr, (sum(regi, pm_omeg(regi,opTimeYr,te))/sum(regi,1)) / 1.06**opTimeYr.val );
pm_teAnnuity(te) = 1/p_discountedLifetime(te) ;

display p_discountedLifetime, pm_teAnnuity;

*** read in data on Nuclear capacities used as bound on vm_cap.fx("2015",regi,"tnrs","1"), vm_deltaCap.fx("2020",regi,"tnrs","1") and vm_deltaCap.up("2025" and "2030")
parameter pm_NuclearConstraint(ttot,all_regi,all_te)       "parameter with the real-world capacities, construction and plans"
/
$ondelim
$include "./core/input/pm_NuclearConstraint.cs4r"
$offdelim
/;
*** avoid negative additions requiremnet for 2020
loop(regi,
if(pm_NuclearConstraint("2020",regi,"tnrs")<0,
    pm_NuclearConstraint("2020",regi,"tnrs")=0;
);
);

*** read project pipeline data of capacities used for setting historical and near-term bounds across technologies
*** coal power projects from Global Energy Monitor
*** CO2 storage capacities from IEA CCU database
parameter p_CapacityBounds(ttot,all_regi,all_te,project_status)        "technology capacity for historical and near-term time steps by project status, project status categories are operational, under construction and planned [GW(output) for energy technologies, MtCO2/yr for carbon management technologies]"
/
$ondelim
$include "./core/input/p_CapacityBounds.cs4r"
$offdelim
/;


*** assumptions on share of completed projects in near-term time steps for projects that are "under construction" or "planned"
p_ProjectsCompletionShare(ttot,regi,te,project_status) = 0;

*** so far this generic near-term bounds implementation only makes assumptions on the completion of coal power projects (pc)
$ifthen.ProjectsNearTerm %c_NearTermProjectCompletion% == "conservative"
*** for coal power assume that 90% of projects under construction will actually be completed in time as well as 50% of currently planned projects
p_ProjectsCompletionShare(ttot,regi,"pc","construction") = 0.9;
p_ProjectsCompletionShare(ttot,regi,"pc","planned") = 0.5;
$elseif.ProjectsNearTerm %c_NearTermProjectCompletion% == "transformative"
*** for coal power assume that 30%% of projects under construction will actually be completed and no currently planned projects
p_ProjectsCompletionShare(ttot,regi,"pc","construction") = 0.3;
$endif.ProjectsNearTerm




*** read in data on CCS capacities and announced projects used as upper and lower bound on vm_co2CCS in 2025 and 2030
parameter p_boundCapCCS(ttot,all_regi,project_status)        "installed and planned capacity of CCS"
/
$ondelim
$include "./core/input/p_boundCapCCS.cs4r"
$offdelim
/;

*** read in indicators on whether CCS is used in 2025 and 2030 (0 = no)
parameter p_boundCapCCSindicator(all_regi)        "CCS used in until 2030"
/
$ondelim
$include "./core/input/p_boundCapCCSindicator.cs4r"
$offdelim
/;

*** read in data on Biochar capacities used as upper and lower bound on Biochar production in 2020 and 2025
parameter p_boundCapBiochar(ttot, all_regi)        "installed and planned capacity of Biochar [t BC/a]"
/
$ondelim
$include "./core/input/p_boundCapBiochar.cs4r"
$offdelim
/;

*** read in CO2 emisisons for 2010, used to fix vm_emiTe.up("2010",regi,"co2")
parameter p_boundEmi(tall,all_regi)        "domestic CO2 emissions that are allowed in 2010 Unit: GtC"
/
$ondelim
$include "./core/input/p_boundEmi.cs4r"
$offdelim
/;


*** In case REMIND is coupled to MAgPIE emissions are obtained from the MAgPIE reporting. 
*** Thus, emission factors are set to zero in core/presolve.gms after MAgPIE has run at least one.

*** capacity factors (nur) are 1 by default
pm_dataren(regi,"nur",rlf,te)     = 1;

*** geothermal heatpumps (geohe) do not get maxprod and nur from f_maxProdGradeRegi files
***   we set regional maxprod to 200EJ = 6.342TWa to represent unlimited potential
pm_dataren(regi,"maxprod","1","geohe") = 6.342;

*RP* hydro, spv and csp get maxprod for all regions and grades from external file
table f_maxProdGradeRegiHydro(all_regi,char,rlf) "input of regionalized maximum from hydro [EJ/a]"
$ondelim
$include "./core/input/f_maxProdGradeRegiHydro.cs3r"
$offdelim
;

pm_dataren(all_regi,"maxprod",rlf,"hydro") = sm_EJ_2_TWa * f_maxProdGradeRegiHydro(all_regi,"maxprod",rlf);
pm_dataren(all_regi,"nur",rlf,"hydro")     = f_maxProdGradeRegiHydro(all_regi,"nur",rlf);


table f_maxProdGradeRegiWindOn(all_regi,char,rlf) "input of regionalized maximum from wind onshore [EJ/a]"
$ondelim
$include "./core/input/f_maxProdGradeRegiWindOn.cs3r"
$offdelim
;
pm_dataren(all_regi,"maxprod",rlf,"windon") = sm_EJ_2_TWa * f_maxProdGradeRegiWindOn(all_regi,"maxprod",rlf);
pm_dataren(all_regi,"nur",rlf,"windon")     = f_maxProdGradeRegiWindOn(all_regi,"nur",rlf);


table f_maxProdGradeRegiWindOff(all_regi,char,rlf) "input of regionalized maximum from wind offshore [EJ/a]"
$ondelim
$include "./core/input/f_maxProdGradeRegiWindOff.cs3r"
$offdelim
;
pm_dataren(all_regi,"maxprod",rlf,"windoff") = sm_EJ_2_TWa * f_maxProdGradeRegiWindOff(all_regi,"maxprod",rlf);
pm_dataren(all_regi,"nur",rlf,"windoff")     = f_maxProdGradeRegiWindOff(all_regi,"nur",rlf);

pm_shareWindPotentialOff2On(regi) =
    sum(rlf $ (rlf.val le 8), pm_dataren(regi,"maxprod",rlf,"windoff"))
  /
    sum(rlf $ (rlf.val le 8), pm_dataren(regi,"maxprod",rlf,"windon"));

pm_shareWindOff(ttot,regi)$(ttot.val >= 2030) = 1;


table f_dataRegiSolar(all_regi,char,all_te,rlf) "input of regionalized data for solar [EJ/a]"
$ondelim
$include "./core/input/f_dataRegiSolar.cs3r"
$offdelim
;
pm_dataren(all_regi,"maxprod",rlf,"csp")      = sm_EJ_2_TWa * f_dataRegiSolar(all_regi,"maxprod","csp",rlf);
pm_dataren(all_regi,"maxprod",rlf,"spv")      = sm_EJ_2_TWa * f_dataRegiSolar(all_regi,"maxprod","spv",rlf);
pm_dataren(all_regi,"nur",rlf,"spv")          = f_dataRegiSolar(all_regi,"nur","spv",rlf);
p_datapot(all_regi,"limitGeopot",rlf,"pesol") = f_dataRegiSolar(all_regi,"limitGeopot","spv",rlf);
pm_data(all_regi,"luse","spv")                = 0.001 * f_dataRegiSolar(all_regi,"luse","spv","1");

*** RP: rescale CSP capacity factors in REMIND
*** In the DLR resource data input files, the numbers are based on a SM3/12h setup,
*** while the cost data from IEA seems rather based on a SM2/6h setup (with 40% average CF).
*** Accordingly, decrease CF in REMIND to 2/3 of the DLR values (no need to correct maxprod,
*** as here no miscalculation of total energy yield takes place, in contrast to wind)
pm_dataren(all_regi,"nur",rlf,"csp")          = 2/3 * f_dataRegiSolar(all_regi,"nur","csp",rlf);


table f_maxProdGeothermal(all_regi,char) "input of regionalized maximum from geothermal [EJ/a]"
$ondelim
$include "./core/input/f_maxProdGeothermal.cs3r"
$offdelim
;

*** Ensure that all regions have at least a minimum potential of 0.01 EJ to prevent infeasibilities.
pm_dataren(all_regi,"maxprod","1","geohdr") = sm_EJ_2_TWa * max(0.01 , f_maxProdGeothermal(all_regi,"maxprod") ) ;


display p_datapot, pm_dataren;

***---------------------------------------------------------------------------
*** calculate average capacity factors for renewables in 2015
*** --------------------------------------------------------------------------
loop(regi,
  loop(teReNoBio(te),
    p_aux_capToDistr(regi,te) = pm_histCap("2015",regi,te) $ (pm_histCap("2015",regi,te) gt sm_eps);

*** Knowing the historical capacity (pm_histCap) in 2015, let us estimate on which grades this capacity was distributed.
*** We assume that the best grades were filled first, but only up to 80% of their potential.
    s_aux_cap_remaining = p_aux_capToDistr(regi,te);
    loop(teRe2rlfDetail(te,rlf) $ (pm_dataren(regi,"nur",rlf,te) > 0),
      if(s_aux_cap_remaining > 0,
        p_aux_capThisGrade(regi,te,rlf) = min(
            s_aux_cap_remaining,
            0.8 * pm_dataren(regi,"maxprod",rlf,te) / pm_dataren(regi,"nur",rlf,te)); !! installedCapacity = maxprod / capacityFactor
        s_aux_cap_remaining = s_aux_cap_remaining - p_aux_capThisGrade(regi,te,rlf);
      );
    );  !! teRe2rlfDetail

*** With this estimated distribution of capacity across grades (p_aux_capThisGrade),
*** let us compute the average capacity factor of each technology in 2015 (p_avCapFac2015).
    p_avCapFac2015(regi,te) =
        sum(teRe2rlfDetail(te,rlf),
          p_aux_capThisGrade(regi,te,rlf) * pm_dataren(regi,"nur",rlf,te))
      /
        (sum(teRe2rlfDetail(te,rlf), p_aux_capThisGrade(regi,te,rlf))
        + sm_eps)
  );    !! teReNoBio
);      !! regi


display p_aux_capToDistr, s_aux_cap_remaining, p_aux_capThisGrade, p_avCapFac2015, p_inco0;


parameter p_histCapFac(tall,all_regi,all_te)     "Capacity factor (fraction of the year that a plant is running) of installed capacity in 2015"
/
$ondelim
$include "./core/input/p_histCapFac.cs4r"
$offdelim
/;

*** Capacity factor for wind and solar
*** Effective capacity factor pm_dataren("nur") * pm_cf scales from historical values in 2015 to grade-based values in 2040
***   pm_dataren("nur",rlf) is the capacity factor of a given rlf grade
***   pm_cf is a multiplier that scales linearly from p_aux_capacityFactorHistOverREMIND in 2015 to 1 in 2040
*** This scaling accounts for lag effects, for instance turbines in the 2000s were much smaller hence yielding lower capacity factors
p_aux_capacityFactorHistOverREMIND(regi,teVRE) = 1;
p_aux_capacityFactorHistOverREMIND(regi,teVRE) $ (p_histCapFac("2015",regi,teVRE) and p_avCapFac2015(regi,teVRE)) =
  p_histCapFac("2015",regi,teVRE) / p_avCapFac2015(regi,teVRE);

loop(t $ (t.val ge 2015 AND t.val lt 2040),
  pm_cf(t,regi,teVRE) =
    pm_cf(t,regi,teVRE) !! always 1 for VRE in f_cf, but could be modified by modules
    * ( (2040 - pm_ttot_val(t)) * p_aux_capacityFactorHistOverREMIND(regi,teVRE)
      + (pm_ttot_val(t) - 2015)
    ) / (2040 - 2015)
);

*CG* set storage and grid of windoff to be the same as windon
pm_cf(t,regi,"storwindoff") = pm_cf(t,regi,"storwindon");
pm_cf(t,regi,"gridwindoff") = pm_cf(t,regi,"gridwindon");



display p_aux_capacityFactorHistOverREMIND, pm_dataren, pm_cf;


*** FS: sensitivity scenarios for renewable potentials
$ifthen.VREPot_Factor not "%c_VREPot_Factor%" == "off"
  loop(te$(p_VREPot_Factor(te)),
    pm_dataren(regi,"maxprod",rlf,te)$( NOT( p_aux_capThisGrade(regi,te,rlf))) = pm_dataren(regi,"maxprod",rlf,te) * p_VREPot_Factor(te);
  );
$endif.VREPot_Factor


*** -----------------------------------------------------------------

pm_dataeta(tall,regi,te) = f_dataetaglob(tall,te);

*** adjust which technologies have time-varying etas
display f_dataetaglob;
display teEtaIncr;
loop(te,
        teEtaIncr(te) = no;
        teEtaIncr(te) = yes$(f_dataetaglob('1900',te) > 0);
);
teEtaConst(te) = not teEtaIncr(te);
display teEtaIncr;

*** import regionalized storage potential:
table f_geoStorPot(all_regi,char)                       "different categories of geological storage potential for CO2. Unit: GtC"
$ondelim
$include "./core/input/f_geoStorPot.cs3r"
$offdelim
;

*** set onshore and offshore storage potential according to c_geoStorPotScen
if (c_geoStorPotScen eq 1,
  pm_dataccs(all_regi, "quan", "ccsinjeon")  = f_geoStorPot(all_regi, "potTechOn");
  pm_dataccs(all_regi, "quan", "ccsinjeoff") = f_geoStorPot(all_regi, "potTechOff");
elseif (c_geoStorPotScen eq 2),
  pm_dataccs(all_regi, "quan", "ccsinjeon")  = f_geoStorPot(all_regi, "potLimOn");
  pm_dataccs(all_regi, "quan", "ccsinjeoff") = f_geoStorPot(all_regi, "potLimOff");
elseif (c_geoStorPotScen eq 3),
  pm_dataccs(all_regi, "quan", "ccsinjeon")  = f_geoStorPot(all_regi, "mixedOld");
  pm_dataccs(all_regi, "quan", "ccsinjeoff") = 0.00001;
);

***-----------------------------------------------------------------------------
*** adjustment cost parameter
***-----------------------------------------------------------------------------
*** import regional offset for adjustment cost calculations
parameter p_adj_deltacapoffset(tall,all_regi,all_te)     "adjustment cost offset to prevent delay of capacity addition"
/
$ondelim
$include "./core/input/p_adj_deltacapoffset.cs4r"
$offdelim
/;
p_adj_deltacapoffset("2015",regi,"tnrs") = 1;
p_adj_deltacapoffset("2015",regi,"windoff") = p_adj_deltacapoffset("2010",regi,"windon");
p_adj_deltacapoffset("2020",regi,"windoff") = p_adj_deltacapoffset("2010",regi,"windon");




*** share of PE2SE capacities in 2005 depends on GDP-MER
p_adj_seed_reg(t,regi) = pm_gdp(t,regi) * 1e-4;


*** set global seed value of adjustment costs parameterization
*** lower seed values let adjustment cost start to have influence already at lower growth rates
loop(ttot$(ttot.val ge 2005),
*** standard setting
  p_adj_seed_te(ttot,regi,te)           = 1.00;
*** standard setting for carbon capture technologies with lower seed value
  p_adj_seed_te(ttot,regi,teCCS)        = 0.25;
*** fossil technologies
  p_adj_seed_te(ttot,regi,"gasftrec")   = 0.25;
  p_adj_seed_te(ttot,regi,"gasftcrec")  = 0.25;
  p_adj_seed_te(ttot,regi,"igcc")       = 0.50;
  p_adj_seed_te(ttot,regi,"coaltr")     = 4.00;
  p_adj_seed_te(ttot,regi,"coalftrec")  = 0.25;
  p_adj_seed_te(ttot,regi,"coalftcrec") = 0.25;
*** renewables and nuclear  
  p_adj_seed_te(ttot,regi,"geohdr")     = 0.1;
  p_adj_seed_te(ttot,regi,"hydro")      = 0.25;
  p_adj_seed_te(ttot,regi,"windoff")    = 0.5;
  p_adj_seed_te(ttot,regi,"spv")        = 1.5;
  p_adj_seed_te(ttot,regi,"csp")        = 0.25;
  p_adj_seed_te(ttot,regi,"tnrs")       = 0.25;
*** green hydrogen and synthetic fuels
  p_adj_seed_te(ttot,regi,"elh2")       = 0.5;
  p_adj_seed_te(ttot,regi,"MeOH")       = 0.5;
  p_adj_seed_te(ttot,regi,"h22ch4")     = 0.5;
*** CDR technologies  
  p_adj_seed_te(ttot,regi,'dac')        = 0.25;
  p_adj_seed_te(ttot,regi,'oae_ng')     = 0.25;
  p_adj_seed_te(ttot,regi,'oae_el')     = 0.25;
$ifthen.cm_subsec_model_steel "%cm_subsec_model_steel%" == "processes"
*** steel technologies
  p_adj_seed_te(ttot,regi,"bfcc")       = 0.02;
  p_adj_seed_te(ttot,regi,"idrcc")      = 0.02;
$endif.cm_subsec_model_steel

*RP: for comparison of different technologies:
*** pm_conv_cap_2_MioLDV <- 650  # The world has slightly below 800million cars in 2005 (IEA TECO2), so with a global vm_cap of 1.2, this gives ~650
*** ==> 1TW power plant ~ 650 million LDV

*** set adjustment cost coefficients, higher values increase adjustment costs
*** standard setting
  p_adj_coeff(ttot,regi,te)             = 0.25;
*** standard setting for carbon capture technologies with higher adjustment costs
  p_adj_coeff(ttot,regi,teCCS)          = 1.0;
*** fossil technologies
  p_adj_coeff(ttot,regi,"ngcc")         = 0.4;
  p_adj_coeff(ttot,regi,"gaschp")       = 0.4;
  p_adj_coeff(ttot,regi,"gash2")        = 0.35;
  p_adj_coeff(ttot,regi,"gasftrec")     = 0.4;
  p_adj_coeff(ttot,regi,"igcc")         = 0.5;
  p_adj_coeff(ttot,regi,"pc")           = 0.5;
  p_adj_coeff(ttot,regi,"coalchp")      = 0.5;
  p_adj_coeff(ttot,regi,"coaltr")       = 0.1;
  p_adj_coeff(ttot,regi,"coalftrec")    = 0.6;
  p_adj_coeff(ttot,regi,"coalh2")       = 0.55;
*** biomass technologies
  p_adj_coeff(ttot,regi,"biochp")       = 0.55;
  p_adj_coeff(ttot,regi,"bioigcc")      = 0.55;
  p_adj_coeff(ttot,regi,"bioftrec")     = 0.65;
  p_adj_coeff(ttot,regi,"bioh2")        = 0.6;
*** renewables and nuclear
  p_adj_coeff(ttot,regi,"geohdr")       = 2.0;
  p_adj_coeff(ttot,regi,"hydro")        = 1.0;
  p_adj_coeff(ttot,regi,"windon")       = 0.25;
  p_adj_coeff(ttot,regi,"windoff")      = 0.35;
  p_adj_coeff(ttot,regi,"spv")          = 0.18;
  p_adj_coeff(ttot,regi,"tnrs")         = 1.0;
*** VRE storage and grid
  p_adj_coeff(ttot,regi,teGrid)         = 0.3;
  p_adj_coeff(ttot,regi,teStor)         = 0.05;
*** green hydrogen and synthetic fuels
  p_adj_coeff(ttot,regi,"elh2")         = 0.5;
  p_adj_coeff(ttot,regi,"MeOH")         = 0.5;
  p_adj_coeff(ttot,regi,"h22ch4")       = 0.5;
*** CO2 storage and CDR technologies
  p_adj_coeff(ttot,regi,teccsinje)      = 1.0;
  p_adj_coeff(ttot,regi,"biopyronly")   = 0.55; !! like biochp and bioigcc;
  p_adj_coeff(ttot,regi,"biopyrhe")     = 0.55; !! like biochp and bioigcc;
  p_adj_coeff(ttot,regi,"biopyrchp")    = 0.55; !! like biochp and bioigcc;
  p_adj_coeff(ttot,regi,"biopyrliq")    = 0.65; !! like bioftrec;
  p_adj_coeff(ttot,regi,"dac")          = 0.8;
  p_adj_coeff(ttot,regi,'oae_ng')       = 0.8;
  p_adj_coeff(ttot,regi,'oae_el')       = 0.8;
  p_adj_coeff(ttot,regi,'weathering')   = 1.0;
$ifthen.cm_subsec_model_steel "%cm_subsec_model_steel%" == "processes"
*** steel technologies
  p_adj_coeff(ttot,regi,"bfcc")         = 4.0;
  p_adj_coeff(ttot,regi,"idrcc")        = 4.0;
$endif.cm_subsec_model_steel
);

***Rescaling adj seed and coeff if adj cost multiplier switches are on
$ifthen not "%cm_adj_seed_multiplier%" == "off"
   p_adj_seed_te(ttot,regi,te)$(p_adj_seed_multiplier(te)) = p_adj_seed_multiplier(te) * p_adj_seed_te(ttot,regi,te);
$endif

$ifthen not "%cm_adj_coeff_multiplier%" == "off"
  p_adj_coeff(ttot,regi,te)$(p_adj_coeff_multiplier(te)) = p_adj_coeff_multiplier(te) * p_adj_coeff(ttot,regi,te);
$endif

***Overwritting adj seed and coeff if adj cost overwrite switches are on
$ifthen not "%cm_adj_seed_cont%" == "off"
  p_adj_seed_te(ttot,regi,te)$p_new_adj_seed(te) = p_new_adj_seed(te);
$elseIf not "%cm_adj_seed%" == "off"
  p_adj_seed_te(ttot,regi,te)$p_new_adj_seed(te) = p_new_adj_seed(te);
$endif

$ifthen not "%cm_adj_coeff_cont%" == "off"
  p_adj_coeff(t,regi,te)$p_new_adj_coeff(te) = p_new_adj_coeff(te);
$elseIf not "%cm_adj_coeff%" == "off"
  p_adj_coeff(t,regi,te)$p_new_adj_coeff(te) = p_new_adj_coeff(te);
$endif

p_adj_coeff(ttot,regi,te)            = 32 * p_adj_coeff(ttot,regi,te);  !! Rescaling all adjustment cost coefficients

p_adj_coeff_Orig(ttot,regi,te)    = p_adj_coeff(ttot,regi,te);
p_adj_seed_te_Orig(ttot,regi,te)  = p_adj_seed_te(ttot,regi,te);


*** -----------------------------------------------------------------------------
*** ------------ emission budgets and their time periods ------------------------
*** -----------------------------------------------------------------------------

*** definition of budgets on energy emissions in GtC and associated time period
sm_t_start        = 2005;
sm_endBudgetCO2eq      = 2110;
*cb single budget should cover the full modeling time, as otherwise CO2 prices show strange behaviour around 2100 (and rest of behaviour is also biased by foresight of cap-free post 2100)
if (cm_emiscen eq 6,
sm_endBudgetCO2eq      = 2150;
);

sm_budgetCO2eqGlob = 20000.0000;

*JeS values for multigasscen = 1 are only estimates which may not meet the forcing target, only those for multigasscen = 2 have already been tested.
if(cm_emiscen eq 6,
  if(cm_multigasscen eq 1,
$if  "%cm_rcp_scen%" == "rcp20"   sm_budgetCO2eqGlob = 250.0000;
$if  "%cm_rcp_scen%" == "rcp26"   sm_budgetCO2eqGlob = 273.0000;
$if  "%cm_rcp_scen%" == "rcp37"   sm_budgetCO2eqGlob = 350.0000;
$if  "%cm_rcp_scen%" == "rcp45"   sm_budgetCO2eqGlob = 420.0000;
$if  "%cm_rcp_scen%" == "rcp60"   sm_budgetCO2eqGlob = 1000.0000;
$if  "%cm_rcp_scen%" == "rcp85"   sm_budgetCO2eqGlob = 20000.0000;
$if  "%cm_rcp_scen%" == "none"    sm_budgetCO2eqGlob = 20000.0000;
  );
  if(cm_multigasscen eq 2,
$if  "%cm_rcp_scen%" == "rcp20"   sm_budgetCO2eqGlob = 500.0000;
     if(c_co2captureEnergy eq 1,
$if  "%cm_rcp_scen%" == "rcp26"   sm_budgetCO2eqGlob = 530.0000;
     );
     if(c_co2captureEnergy gt 1,
$if  "%cm_rcp_scen%" == "rcp26"   sm_budgetCO2eqGlob = 700.0000;
     );
$if  "%cm_rcp_scen%" == "rcp37"   sm_budgetCO2eqGlob = 1000.0000;
$if  "%cm_rcp_scen%" == "rcp45"   sm_budgetCO2eqGlob = 1273.0000;
$if  "%cm_rcp_scen%" == "rcp60"   sm_budgetCO2eqGlob = 2700.0000;
$if  "%cm_rcp_scen%" == "rcp85"   sm_budgetCO2eqGlob = 20000.0000;
$if  "%cm_rcp_scen%" == "none"    sm_budgetCO2eqGlob = 20000.0000;
  );
);

display sm_budgetCO2eqGlob;
***-----------------------------------------------------------------------------


*** Load historical carbon prices defined in $/t CO2, need to be rescaled to right unit
pm_taxCO2eq(ttot,regi)$(ttot.val le 2020) = 0;
parameter fm_taxCO2eqHist(ttot,all_regi)       "historic CO2 prices [$/tCO2]"
/
$ondelim
$include "./core/input/pm_taxCO2eqHist.cs4r"
$offdelim
/;
pm_taxCO2eq(ttot,regi)$(ttot.val le 2020) = fm_taxCO2eqHist(ttot,regi) * sm_DptCO2_2_TDpGtC;


*** some balances are not matching by small amounts;
*** the differences are cancelled out here!!!
pm_cesdata(ttot,regi,in,"offset_quantity")$(ttot.val ge 2005)       = 0;

***-----------------------------------------------------------------
*RP* vintages
***-----------------------------------------------------------------
table p_vintage_glob_in(opTimeYr,all_te)         "read-in of global historical vintage structure. Unit: arbitrary (automatic rescaling to 1 in REMIND)"
$include "./core/input/generisdata_vintages.prn"
;

pm_vintage_in(regi,opTimeYr,te) = p_vintage_glob_in(opTimeYr,te);

*RP* 2015-12-09: make sure that all technologies have a pm_vintage_in value > 0 in 2005. If a technology should not be built, this is modeled by
*** setting mix0 = 0, but NOT by setting the vintage value to 0!
*** Setting the vintage value to 0 is error-prone, because it would create an inconsistency between initialcap2 and the calculation of initial 2005 capacities in preloop.
loop(te,
  loop(regi,
    if(pm_vintage_in(regi,"1",te) = 0, pm_vintage_in(regi,"1",te) = 1 )
  );
);



*** ---- FE demand trajectories for calibration -------------------------------

Table
f_fedemandInd(tall,all_regi,all_demScen,all_in) "final energy demand in industry"
$offlisting
$ondelim
$include "./core/input/f_fedemandInd.cs3r"
$offdelim
$onlisting
;

pm_fedemandInd(tall,regi,in) = f_fedemandInd(tall,regi,"%cm_demScen%",in);
*** data input for industry FE that is no part of the CES tree 
*** needed for process-based steel implementation, where these items are not part of "in"
pm_fedemandInd(tall,regi,ppfen_no_ces_use) = f_fedemandInd(tall,regi,"%cm_demScen%",ppfen_no_ces_use);

*** RCP-dependent demands in buildings (climate impact)
Table
f_fedemandBuild(tall,all_regi,all_demScen,all_rcp_scen,all_in) "RCP-dependent final energy demand in buildings"
$offlisting
$ondelim
$include "./core/input/f_fedemandBuild.cs3r"
$offdelim
$onlisting
;

pm_fedemandBuild(tall,regi,cal_ppf_buildings_dyn36) = f_fedemandBuild(tall,regi,"%cm_demScen%","%cm_rcp_scen_build%",cal_ppf_buildings_dyn36);

*** Scale demand across industry (FE and UE) and building sectors (FE; UE happens in module 36)
$ifthen.scaleDemand not "%cm_scaleDemand%" == "off"
  loop((tall,tall2,all_regi) $ pm_scaleDemand(tall,tall2,all_regi),
    loop(t $ t.val > tall.val,
      pm_fedemandInd(t,all_regi,all_in)   $ (t.val < tall2.val)  = pm_fedemandInd(t,all_regi,all_in)   * macro_interpolate(t.val,tall.val,tall2.val,1,pm_scaleDemand(tall,tall2,all_regi));
      pm_fedemandBuild(t,all_regi,all_in) $ (t.val < tall2.val)  = pm_fedemandBuild(t,all_regi,all_in) * macro_interpolate(t.val,tall.val,tall2.val,1,pm_scaleDemand(tall,tall2,all_regi));
      pm_fedemandInd(t,all_regi,all_in)   $ (t.val >= tall2.val) = pm_fedemandInd(t,all_regi,all_in)   * pm_scaleDemand(tall,tall2,all_regi);
      pm_fedemandBuild(t,all_regi,all_in) $ (t.val >= tall2.val) = pm_fedemandBuild(t,all_regi,all_in) * pm_scaleDemand(tall,tall2,all_regi);
    );
  );
$endif.scaleDemand

*** Scale FE and UE demand for chemicals
$ifthen.scaleDemandChem not "%cm_scaleDemandChem%" == "off"
  loop((tall,tall2,all_regi) $ pm_scaleDemandChem(tall,tall2,all_regi),
    loop((t,all_in) $ (t.val > tall.val and secInd37_2_pf("chemicals",all_in)),
      pm_fedemandInd(t,all_regi,all_in) $ (t.val < tall2.val)  = pm_fedemandInd(t,all_regi,all_in) * macro_interpolate(t.val,tall.val,tall2.val,1,pm_scaleDemandChem(tall,tall2,all_regi));
      pm_fedemandInd(t,all_regi,all_in) $ (t.val >= tall2.val) = pm_fedemandInd(t,all_regi,all_in) * pm_scaleDemandChem(tall,tall2,all_regi);
    );
  );
$endif.scaleDemandChem


$ifthen.scaleDemandBuildTable not "%cm_scaleDemandBuildTable%" == "off"
*** Scale FE demand in building sectors, using file with following format:
*** 2025,USA,1.00
*** 2030,USA,0.9
*** 2035,USA,0.8

Parameter f_scaleDemandBuildTable(ttot,all_regi) "Rescaling factor on industry final energy and usable energy demand, read-in from a table"
/
$ondelim
$include "./core/input/%cm_scaleDemandBuildTable%.cs4r"
$offdelim
/;

pm_scaleDemandBuildTable(t,regi) = f_scaleDemandBuildTable(t,regi);
pm_scaleDemandBuildTable(t,regi) $ (t.val < 2030 ) = 1;  !! ensure that historic data is not changed
pm_scaleDemandBuildTable(t,regi) $ ( pm_scaleDemandBuildTable(t,regi) le 0) = 1;  !! If no multiplier was entered or a negative value was entered, override by 1. (FE values <0 are not possible)
pm_scaleDemandBuildTable(t,regi) $ (t.val > 2100 ) = pm_scaleDemandBuildTable("2100",regi); !! continue 2100 multiplier until end of time

  loop( (t,regi,in) $ in_buildings_dyn36(in) ,
    pm_fedemandBuild(t,regi,in) = pm_fedemandBuild(t,regi,in) * pm_scaleDemandBuildTable(t,regi)
  );
$endif.scaleDemandBuildTable

$ifthen.scaleDemandIndTable not "%c_scaleDemandIndTable%" == "off"
*** Scale FE demand in industry sectors, using file with following format:
*** 2025,USA,1.00
*** 2030,USA,0.9
*** 2035,USA,0.8

Parameter f_scaleDemandIndTable(ttot,all_regi) "Rescaling factor on industry final energy and usable energy demand, read-in from a table"
/
$ondelim
$include "./core/input/%c_scaleDemandIndTable%.cs4r"
$offdelim
/;

p_scaleDemandIndTable(t,regi) $ (t.val > 2025 ) = f_scaleDemandIndTable(t,regi);
p_scaleDemandIndTable(t,regi) $ (t.val < 2030 ) = 1;  !! ensure that historic data is not changed
p_scaleDemandIndTable(t,regi) $ ( p_scaleDemandIndTable(t,regi) le 0) = 1;  !! If no multiplier was entered or a negative value was entered, override by 1. (FE values <0 are not possible)
p_scaleDemandIndTable(t,regi) $ (t.val > 2100 ) = p_scaleDemandIndTable("2100",regi); !! continue 2100 multiplier until end of time

  loop( (t,regi,in) $ in_industry_dyn37(in) ,
    pm_fedemandInd(t,regi,in) = pm_fedemandInd(t,regi,in) * p_scaleDemandIndTable(t,regi)
  );
$endif.scaleDemandIndTable

*** initialize absolute deviation of global cumulated CO2 emissions budget from target budget
sm_globalBudget_absDev = 0;


if (cm_startyear gt 2005,
*' load production values from reference gdx to allow penalizing changes vs reference run in the first time step via q_changeProdStartyearCost/q21_taxrevChProdStartYear
execute_load "input_ref.gdx", p_prodSeReference = vm_prodSe.l;
execute_load "input_ref.gdx", pm_prodFEReference = vm_prodFe.l;
execute_load "input_ref.gdx", p_prodUeReference = v_prodUe.l;
execute_load "input_ref.gdx", p_co2CCSReference = vm_co2CCS.l;
);

p_prodAllReference(t,regi,te) =
    sum(pe2se(enty,enty2,te),  p_prodSeReference(t,regi,enty,enty2,te) )
  + sum(se2se(enty,enty2,te),  p_prodSeReference(t,regi,enty,enty2,te) )
  + sum(se2fe(enty,enty2,te),  pm_prodFEReference(t,regi,enty,enty2,te) )
  + sum(fe2ue(enty,enty2,te),  p_prodUeReference(t,regi,enty,enty2,te) )
  + sum(ccs2te(enty,enty2,te), sum(teCCS2rlf(te,rlf), p_co2CCSReference(t,regi,enty,enty2,te,rlf) ) )
;

*' initialize vm_changeProdStartyearCost for tax calculation
vm_changeProdStartyearCost.l(t,regi,te) = 0;

*** EOF ./core/datainput.gms

# Climate assessment in REMIND: MAGICC7 and the `15_climate` module

This tutorial explains how a REMIND run turns its emissions into climate outcomes with the `climate-assessment` package and the MAGICC7 climate emulator, how those outcomes are reported, and scenarios in which climate outcomes can be feed back into the optimization. The top is an overview and use cases for getting started. The bottom is a reference, R1 to R10, for the detail. The overview links down where it skips something.

## Table of contents

Overview
- [In one picture](#in-one-picture)
- [The four stages, and the feedback loop](#the-four-stages-and-the-feedback-loop)
- [Report mode versus iteration mode](#report-mode-versus-iteration-mode)

Use cases
- [A. Report climate outcomes for a run](#a-report-climate-outcomes-for-a-run)
- [B. Run with climate feedback: damages and the social cost of carbon](#b-run-with-climate-feedback-damages-and-the-social-cost-of-carbon)

Setup
- [How it is configured](#how-it-is-configured)
- [Config profiles](#config-profiles)
- [How REMIND calls the tools](#how-remind-calls-the-tools)

Reference
- [R1. Emission inputs to climate assessment](#r1-emission-inputs-to-climate-assessment)
- [R2. Harmonization and infilling](#r2-harmonization-and-infilling)
- [R3. Emulation: openscm-runner and MAGICC](#r3-emulation-openscm-runner-and-magicc)
- [R4. Inside climate-assessment: from raw runs to reported outcomes](#r4-inside-climate-assessment-from-raw-runs-to-reported-outcomes)
- [R5. The climate outcomes](#r5-the-climate-outcomes)
- [R6. Coupling, interim runs, and the impulse response](#r6-coupling-interim-runs-and-the-impulse-response)
- [R7. Writing results back into REMIND](#r7-writing-results-back-into-remind)
- [R8. How REMIND uses the climate quantities](#r8-how-remind-uses-the-climate-quantities)
- [R9. Appendix: every emission variable](#r9-appendix-every-emission-variable)
- [R10. Appendix: debugging the climate step](#r10-appendix-debugging-the-climate-step)

---

# Overview

## In one picture

```
REMIND solve ──► fulldata.gdx
                     │
   reporting output script: convGDX2MIF ──► REMIND_generic_<scen>.mif
                     │
   MAGICC7_AR6.R output script
     ├─ emissionDataForClimateAssessment  (mif ──► IAMC emissions csv)
     ├─ ca-harmonize-infill   aneris harmonizes, silicone infills   ──► complete gas set
     ├─ ca-run-climate        openscm-runner ──► MAGICC7 (drawnset), then native post-processing
     └─ cleanUp + append      climate outcomes ──► back into the mif

in-loop variant (during the solve, not after):
   15_climate/magicc7_ar6/postsolve.gms ──► climateAssessmentInterimRun.R ──► pm_globalMeanTemperature, p15_forc_magicc
                                                               └─► damages, carbon price, target seeking
```

## The four stages, and the feedback loop

1. **Emissions.** REMIND reports emissions, mapped to IAMC names. See [R1](#r1-emission-inputs-to-climate-assessment).
2. **Harmonization and infilling.** Emissions are anchored to a shared history and completed to MAGICC's emission types. See [R2](#r2-harmonization-and-infilling).
3. **Emulation.** MAGICC7 runs over a parameter ensemble, then `climate-assessment` recalibrates and reduces the ensemble to reported outcomes. See [R3](#r3-emulation-openscm-runner-and-magicc) and [R4](#r4-inside-climate-assessment-from-raw-runs-to-reported-outcomes).
4. **Reporting.** The outcomes are appended to the mif. See [R7](#r7-writing-results-back-into-remind).

The reason the pipeline exists at all is the feedback loop. In coupled runs the climate step runs inside the solve, and its temperature, forcing, and impulse response drive damages, the carbon price, and target seeking. See [R8](#r8-how-remind-uses-the-climate-quantities). If you only read one reference section to understand the why, read R8.

## Report mode versus iteration mode

The same tools run two ways, and the split governs almost everything.

- **Report mode** is an output script, `MAGICC7_AR6.R`, run after the solve. It produces the reported outcomes using the full 600-member drawnset. The drawnset is the calibrated ensemble of MAGICC parameter sets.
- **Iteration mode** is driven from GAMS `postsolve.gms` during the solve, through `climateAssessmentInterimRun.R`. It runs a single parameter set for speed and feeds temperature and radiative forcing back into the optimization, plus sea-level rise if `cm_SLR` is on.

Impulse mode is a variant of iteration mode that builds the temperature impulse response. See [R6](#r6-coupling-interim-runs-and-the-impulse-response).

---

# Use cases

## A. Report climate outcomes for a run

The default. You want MAGICC temperature, forcing, concentrations, and probabilities reported next to all other REMIND results.

- **Switched on by default**, since `MAGICC7_AR6` is listed in `cfg$output`. After a REMIND run completes, `output.R` runs it. It reads the mif, so `reporting` must come earlier in `cfg$output`.
- **You get** the full outcome set at various percentiles, appended to the mif under the prefix `MAGICC7 AR6|`. See [R5](#r5-the-climate-outcomes).
- **Detail** in [R3](#r3-emulation-openscm-runner-and-magicc), [R4](#r4-inside-climate-assessment-from-raw-runs-to-reported-outcomes), [R7](#r7-writing-results-back-into-remind).

## B. Run with climate feedback: damages and the social cost of carbon

A cost-benefit or social-optimal run, where warming costs the economy and emissions are priced at their own future damage.

- **Switched on by** three settings together (see also [tutorial 21](21_SocialCostOfCarbon.md#how-to-switch-it-on)):
  - the `magicc7_ar6` realization of the `15_climate` module (`cfg$gms$climate <- "magicc7_ar6"`; the default is `off`). Its `postsolve.gms` runs `climateAssessmentInterimRun.R` from the second iteration onward.
  - a `50_damages` realization plus the matching `51_internalizeDamages` realization.
  - `cm_magicc_temperatureImpulseResponse = on` (default `off`). It adds the impulse response as an extra in-loop step, about 10 minutes of runtime.
- **You get** temperature-driven damages on output, and a carbon price equal to the social cost of carbon, recomputed each iteration. See [R8](#r8-how-remind-uses-the-climate-quantities).
- **Detail** in [R6](#r6-coupling-interim-runs-and-the-impulse-response) and [R8](#r8-how-remind-uses-the-climate-quantities).

To broaden the reported variable set, for example sea level rise, is not a separate use case. It is a reporting configuration, covered under [config profiles](#config-profiles).

---

# Setup

## How it is configured

The keys are set in `config/default.cfg` (or per scenario) and written to the run's `cfg.txt`. When a climate step starts, `climateAssessmentConfig(outputDir, mode)` from `remindClimateAssessment` reads them from `cfg.txt`, with `mode` one of `report`, `iteration` or `impulse`.

| Key | Controls | Used in | Default |
| --- | --- | --- | --- |
| `climate_assessment_infiller_db` | the infiller database for missing gases | both modes | the vetted AR6 infiller database |
| `climate_assessment_magicc_bin` | the MAGICC binary | both modes | MAGICC v7.5.3 |
| `climate_assessment_magicc_prob_file_reporting` | the MAGICC parameter sets | report mode | the AR6 drawnset, 600 sets |
| `climate_assessment_magicc_prob_file_iteration` | the MAGICC parameter sets | coupled mode | `RCP20_50.json`, one set despite the name |
| `climate_assessment_archive` | whether to tar the climate data | both modes | `FALSE` |
| `climate_assessment_magicc_extra_config` | profile: raw MAGICC variables to write | report mode | empty |
| `climate_assessment_output_variables_file` | profile: variables to collect back | report mode | empty |
| `climate_assessment_variable_definitions_file` | profile: final names and units | report mode | empty |
| `climate_assessment_output_variables_file_iteration` | the variables MAGICC reports in the interim and impulse runs | coupled mode | empty: temperature, anthropogenic forcing, land CO2 flux, CO2 concentration |
| `pythonPath` | the conda env with `climate-assessment` | both modes | `/p/projects/rd3mod/python/environments/climate-assessment` |

## Config profiles

The three profile keys form a matched set that lets report mode report a wider MAGICC variable set without changing Python code. Empty keys give the built-in AR6 set.

| Profile file | Emulator flag | Effect |
| --- | --- | --- |
| `<profile>_magicc_extra_config.json` | `--magicc-extra-config` | sets MAGICC `out_dynamic_vars`, the raw `DAT_*` variables to write |
| `<profile>_output_variables_report.json` | `--output-variables-file` | the variables `climate-assessment` collects back from openscm-runner |
| `<profile>_variable_definitions.csv` | `--variable-definitions-file` | the final name and unit for each collected variable |

A variable must appear in all three files, usually under a different name in each. Two profiles ship with `remindClimateAssessment` in [`inst/variableProfiles/`](https://github.com/pik-piam/remindClimateAssessment/tree/daf8882983db61a1e9c7e659c4dfd5b8dafb1324/inst/variableProfiles); its [README](https://github.com/pik-piam/remindClimateAssessment/blob/daf8882983db61a1e9c7e659c4dfd5b8dafb1324/inst/variableProfiles/README.md) explains the naming and how to add a variable.

- **`pbo`** adds ocean-surface pCO2 and stratospheric chlorine and works with the standard MAGICC binary: [`pbo_magicc_extra_config.json`](https://github.com/pik-piam/remindClimateAssessment/blob/daf8882983db61a1e9c7e659c4dfd5b8dafb1324/inst/variableProfiles/pbo_magicc_extra_config.json), [`pbo_output_variables_report.json`](https://github.com/pik-piam/remindClimateAssessment/blob/daf8882983db61a1e9c7e659c4dfd5b8dafb1324/inst/variableProfiles/pbo_output_variables_report.json), [`pbo_variable_definitions.csv`](https://github.com/pik-piam/remindClimateAssessment/blob/daf8882983db61a1e9c7e659c4dfd5b8dafb1324/inst/variableProfiles/pbo_variable_definitions.csv).
- **`slr`** adds sea-level rise and its components. It needs an SLR-capable MAGICC binary (`default.cfg` has its path commented out next to `climate_assessment_magicc_bin`) and a matching parameter set: [`slr_magicc_extra_config.json`](https://github.com/pik-piam/remindClimateAssessment/blob/daf8882983db61a1e9c7e659c4dfd5b8dafb1324/inst/variableProfiles/slr_magicc_extra_config.json), [`slr_output_variables_report.json`](https://github.com/pik-piam/remindClimateAssessment/blob/daf8882983db61a1e9c7e659c4dfd5b8dafb1324/inst/variableProfiles/slr_output_variables_report.json), [`slr_variable_definitions.csv`](https://github.com/pik-piam/remindClimateAssessment/blob/daf8882983db61a1e9c7e659c4dfd5b8dafb1324/inst/variableProfiles/slr_variable_definitions.csv). A fourth file, [`slr_output_variables_iteration.json`](https://github.com/pik-piam/remindClimateAssessment/blob/daf8882983db61a1e9c7e659c4dfd5b8dafb1324/inst/variableProfiles/slr_output_variables_iteration.json), is for coupled mode (see below).

The three profile keys have no effect in coupled mode, which does not call `ca-run-climate` (next section). Coupled mode has a single key instead, `climate_assessment_output_variables_file_iteration`, with the same format as `<profile>_output_variables_report.json`. Empty keeps the built-in set of `runOpenSCM.py`. To pass sea-level rise to GAMS (`cm_SLR = on`), point it at `slr_output_variables_iteration.json`, which adds `Sea Level Rise` to the built-in set; this also needs the SLR-capable MAGICC binary.

## How REMIND calls the tools

| | Report mode | Coupled mode: interim run | Coupled mode: impulse run |
| --- | --- | --- | --- |
| Script | `scripts/output/single/MAGICC7_AR6.R` | `scripts/input/climateAssessmentInterimRun.R` | `scripts/input/climateAssessmentImpulseResponse.R` |
| Harmonization and infilling | `ca-harmonize-infill` | `ca-harmonize-infill` | none, reuses the interim run's result |
| Emulation | `ca-run-climate`: MAGICC with all parameter sets, then `climate-assessment`'s post-processing ([R4](#r4-inside-climate-assessment-from-raw-runs-to-reported-outcomes)) | `runOpenSCM.py --endyear 2250`: MAGICC with one parameter set, raw output | `runOpenSCM.py --endyear 2200` |
| Output variables | built-in AR6 set, or a profile | built-in set, or `climate_assessment_output_variables_file_iteration` | same as the interim run |
| Result | `MAGICC7 AR6\|` rows appended to the mif | `p15_climate.gdx`, read in `15_climate/magicc7_ar6/postsolve.gms` | `p15_impulse.gdx`, read in the same `postsolve.gms` |

`ca-harmonize-infill` and `ca-run-climate` are the two console commands of the `climate-assessment` package. [`runOpenSCM.py`](https://github.com/pik-piam/remindClimateAssessment/blob/daf8882983db61a1e9c7e659c4dfd5b8dafb1324/inst/runOpenSCM.py) ships with `remindClimateAssessment` and calls openscm-runner directly, so coupled mode skips the post-processing. All commands run in the conda environment at `pythonPath`. REMIND never runs `climate-assessment`'s categorisation; see the note at the end of [R4](#r4-inside-climate-assessment-from-raw-runs-to-reported-outcomes). Report-mode runs from before September 2026 called the scripts `run_harm_inf.py` and `run_clim.py` instead, so their logs look different.

---

# Reference

## R1. Emission inputs to climate assessment

The climate tools consume IAMC-named emissions, not REMIND variables. The bridge is `piamInterfaces::generateIIASASubmission`, called inside `emissionDataForClimateAssessment`, with a named mapping table. The two modes use different sources and different mappings.

**Report mode** reads the mif and uses the `AR6` mapping, which draws from the rich reporting variables, including bunker emissions and the full sector build-up.

| IAMC name | REMIND source |
| --- | --- |
| `Emissions\|CO2` | `Emi\|CO2\|w/ Bunkers` |
| `Emissions\|CO2\|Energy and Industrial Processes` | `Emi\|CO2\|w/ Bunkers\|Energy and Industrial Processes` |
| `Emissions\|CO2\|AFOLU` | `Emi\|CO2\|+\|Land-Use Change` |
| `Emissions\|CH4`, `Emissions\|N2O` | `Emi\|CH4`, `Emi\|N2O` |
| `Emissions\|BC`, `Emissions\|Sulfur` | `Emi\|BC\|w/ Bunkers`, `Emi\|SO2\|w/ Bunkers` |

**Iteration mode** reads the gdx directly through `reportEmiForClimateAssessment` and uses the `climateassessment` mapping, which draws from the `Emi|CA|...` set. That reporter is a trimmed copy of `reportEmi`: global values only, no bunker subtraction, and `Emi|CA|CO2|Energy and Industrial Processes` computed as total minus land use rather than built up from sectors. The point is a cheap, self-consistent minimal set for the in-loop run.

Both paths submit three CO2 series: total, energy-and-industrial, and AFOLU. The next stage keeps only the two sectors (see [R2](#r2-harmonization-and-infilling)). The full variable-by-variable source, status, and method is in [R9](#r9-appendix-every-emission-variable).

## R2. Harmonization and infilling

One command, `ca-harmonize-infill`, runs two steps.

**Harmonization** anchors each scenario's emissions to a shared history in a base year, then blends back to the model trajectory, so later climate results reflect the scenario and not reporting differences in the recent past. The base year is 2015. The engine is `aneris`, called as `aneris.convenience.harmonise_all` once per scenario. Before harmonizing, the emissions are interpolated onto annual steps from 2015 to 2100, so the harmonized and infilled emissions end in 2100; any later year is an extrapolation made downstream (see [R3](#r3-emulation-openscm-runner-and-magicc)). Only the species in `HARMONIZATION_VARIABLES` that are present in the input are harmonized. Each species uses either an explicit override method or the aneris decision tree.

| Method | Species | Rationale |
| --- | --- | --- |
| `reduce_ratio_2080` | CO2 Energy and Industrial Processes (also CO2 total, which REMIND runs never reach, see below) | ratio by choice, converging 2080 |
| `reduce_offset_2150_cov` | CO2 AFOLU | offset avoids blow-up through net-negative |
| `reduce_ratio_2150_cov` | PFC and species, CO, OC, VOC | high historical variance |
| `constant_ratio` | F-Gases and HFC baskets, minor HFCs, SF6 | low reporting confidence |
| aneris decision tree, normally `reduce_ratio_2080` | BC, CH4, N2O, NH3, NOx, Sulfur | no override, so aneris picks per species and REMIND scenario |

The tree applies only where the override list has no entry for a species; `aneris.convenience` then falls back to `default_methods`. "Scenario" here means the REMIND scenario being harmonized, not an SSP or an infiller database scenario. The tree, in `aneris.methods.default_method_choice`, resolves per species and per scenario, with defaults ratio `reduce_ratio_2080`, offset `reduce_offset_2080`, high-variance `reduce_offset_2150_cov`, and a coefficient-of-variation threshold of 10. The coefficient of variation is taken over the year-to-year changes of the historical series, not its levels.

1. history zero in base year, `hist_zero`
2. scenario zero throughout, `model_zero`
3. scenario near zero in base year, offset method if it later goes negative, else `constant_offset`
4. otherwise: if the historical variability exceeds 10, `reduce_offset_2150_cov`; else if the base-year gap is below 50 percent, `reduce_ratio_2080`; else `reduce_ratio_2100` if the pathway goes negative, else `constant_ratio`

For the six tree species, which are positive, nonzero in 2015, and do not go negative, and whose high-variance peers were overridden out, the normal result is `reduce_ratio_2080`. A scenario 50 percent or more away from history in 2015 lands on `constant_ratio`. The variability check uses history only, so it gives the same answer for every scenario; only the base-year gap and the sign of the pathway depend on the scenario. Since 2015 emissions should be nearly the same across REMIND scenarios, the choice should rarely differ between them (expected from the code, not checked across runs). The method is recomputed every call, so a coupled run can switch methods across iterations.

**Infilling** completes MAGICC's gas list from species REMIND does not report, using `silicone`. It predicts a follower gas from a lead. The code tries the harmonized total CO2 first and the harmonized energy-and-industrial CO2 second. For REMIND the lead is always energy-and-industrial CO2, because the input check (`check_reported_co2` in `checks.py`) removes total CO2 whenever both sectors are reported, before harmonization; the log then shows "Nothing to infill" for the total-CO2 lead. Two crunchers are used. A cruncher is a silicone infilling method. Quantile Rolling Windows reads the typical follower value for a similar CO2 level, used for the larger sometimes-missing gases. RMS Closest copies the nearest database scenario by root-mean-square distance, used for the minor fluorinated gases and the Montreal and CFC gases. The database is the AR6 infiller database from `climate_assessment_infiller_db`, except for the Montreal gases, NF3, SO2F2, HFC152a, HFC236fa, HFC365mfc and the PFCs other than CF4, C2F6 and C6F14, which come from a CMIP6 SSP emissions file shipped with `climate-assessment` (`infilling/cmip6-ssps-workflow-emissions.csv`). For a scenario that reports total CO2 and only one sector, the missing sector is computed as the difference; REMIND reports both sectors, so this does not apply. Any infilled CO2 total is dropped at the end, so MAGICC always gets the two sectors and never a total.

Output is `<name>_harmonized_infilled.csv`, the full emissions input for emulation.

## R3. Emulation: openscm-runner and MAGICC

Report mode calls `ca-run-climate`, whose entry point `clim_cli` calls `climate_assessment` in `climate/__init__.py`. Coupled mode calls the lighter `runOpenSCM.py` in `remindClimateAssessment`. Both reach `openscm_runner.run` for the MAGICC7 model. openscm-runner is a thin wrapper over reduced-complexity climate models. It does not contain MAGICC. It launches the external binary and collects results through `pymagicc`, the Python interface to MAGICC's native files.

MAGICC runs once per parameter set. Report mode runs the full 600-set drawnset and summarizes a spread. Coupled mode runs a single set. Report-mode runs span 1750 to 2105 (the `climate-assessment` default); the interim runs of coupled mode go to 2250 (`--endyear 2250` in `climateAssessmentInterimRun.R`) and the impulse runs to 2200. Since the harmonized and infilled emissions end in 2100 ([R2](#r2-harmonization-and-infilling)), `runOpenSCM.py` holds every species constant at its 2100 value up to the end year (it writes the result to `..._harmonized_infilled_extrapolated.csv`).

In report mode each run emits temperature, forcing, ocean heat uptake, CO2, CH4, and N2O concentrations, the atmosphere-to-land and atmosphere-to-ocean carbon fluxes, and the permafrost feedback, configured in `get_magicc7_configurations`. Coupled mode asks only for four: `Surface Air Temperature Change`, `Effective Radiative Forcing|Anthropogenic`, `Net Atmosphere to Land Flux|CO2`, and `Atmospheric Concentrations|CO2` (the default list in `runOpenSCM.py`). Coupled mode also skips all of [R4](#r4-inside-climate-assessment-from-raw-runs-to-reported-outcomes): `runOpenSCM.py` writes the raw MAGICC output, with no recalibration and no percentiles.

Runs are spread over workers, each a copy of the MAGICC binary in its own directory. The R drivers set `MAGICC_EXECUTABLE_7`, `MAGICC_WORKER_ROOT_DIR`, and `MAGICC_WORKER_NUMBER`. Where their files land, how to rerun a step by hand, and common problems are in [R10](#r10-appendix-debugging-the-climate-step).

## R4. Inside climate-assessment: from raw runs to reported outcomes

`ca-run-climate` does more than run MAGICC. When the runs return, `climate-assessment` reshapes, recalibrates, and reduces the raw ensemble before writing anything. This is `climate/post_process.py`, and it is where the reported outcomes, including the percentiles, are made.

1. **Tidy and rename.** Drop unknown units, keep World, rename emulator variables to AR6 names, for example `Surface Air Temperature Change` to `Raw Surface Temperature (GSAT)`. GSAT is global surface air temperature. A MAGICC-specific fix corrects flux units and renames the permafrost variables.
2. **Recalibrate temperature.** Each run is rebased to its own 1850 to 1900 mean. Then one offset shifts the whole ensemble so the ensemble median of the 1995 to 2014 warming equals 0.85 K, the assessed observed warming. The spread is preserved. The result is `Surface Temperature (GSAT)`, alongside the `Raw` series.
3. **Cut the years** to 1995 to 2100 (`--year-filter-first 1995`, `--year-filter-last 2101`, exclusive; REMIND passes neither). The years 2101 to 2105 that MAGICC computed are dropped here.
4. **Derive forcing baskets** by subtraction, Non-CO2 greenhouse-gas and Non-CO2 anthropogenic.
5. **Standardize** names and units against `variable_definitions.csv`. An unknown variable fails the run.
6. **Reduce the ensemble.** This produces the quantiles. For each timeseries, percentiles from the 5th to the 95th including the median, named `...|MAGICCv7.5.3|<p>th Percentile`. For temperature, exceedance probabilities for 1.5 to 5.0 degrees, as a timeseries and as a single value, and peak warming with its year. Only the timeseries go to the `data` sheet of the output; the single values and peak warming go to the `meta` sheet, which REMIND does not read.

The quantiles and the exceedance statistics are both computed here, from the raw ensemble, by counting runs. The exceedance statistics cannot be reconstructed from the percentile timeseries. They are two different reductions.

The batches are combined, every name gets the prefix `AR6 climate diagnostics`, and the summary is written to `..._IAMC_climateassessment.xlsx`, the file report mode reads.

### The word postprocessing means three things

- The step above, inside `ca-run-climate`, computes the quantiles. It always runs, so REMIND always gets them.
- `do_postprocess` adds an IPCC temperature category, a completeness label, and plots. It runs only in the full `workflow` command or a standalone `postprocess` command. REMIND calls neither, so those labels are absent from REMIND runs.
- The REMIND side then renames and appends, which is [R7](#r7-writing-results-back-into-remind).

## R5. The climate outcomes

The reported outcomes carry the fixed prefix `AR6 climate diagnostics`, a tag, not a meaning. Each is a yearly series at the percentiles from [R4](#r4-inside-climate-assessment-from-raw-runs-to-reported-outcomes).

- **Surface temperature** in Kelvin, as an anomaly. A raw GSAT, a recalibrated GSAT, and a raw GMST, which blends sea surface and land air temperature (GMST is not recalibrated).
- **Effective radiative forcing** in W/m^2, total and by agent: CO2, CH4, N2O, ozone, aerosols, the fluorinated and Montreal gases, and summary baskets.
- **Atmospheric concentrations** of CO2, CH4, N2O.
- **Carbon cycle fluxes**, atmosphere to land and ocean, and the permafrost feedback.
- **Ocean heat uptake.**
- **Exceedance probabilities** for 1.5 to 5.0 degrees, as timeseries.

Peak warming, the year of peak warming, and the single-value exceedance probabilities are computed too, but they sit in the `meta` sheet and do not reach the mif.

Report mode appends the full set to the mif, for the years 2005 to 2100. The mif periods after 2100 (2110, 2130, 2150) are `NA` for every `MAGICC7 AR6|` variable, because `climate-assessment` cuts its output at 2100 ([R4](#r4-inside-climate-assessment-from-raw-runs-to-reported-outcomes) step 3). Coupled mode pulls only two, temperature and anthropogenic forcing.

## R6. Coupling, interim runs, and the impulse response

Coupled mode runs the climate step inside the solve, from `remind/modules/15_climate/magicc7_ar6/postsolve.gms`, from the second iteration onward. It unloads `fulldata_postsolve.gdx`, runs `climateAssessmentInterimRun.R`, and loads back `p15_forc_magicc`, `pm_globalMeanTemperature` and, with `cm_SLR = on`, `pm_globalMeanSLR`. The interim script builds the minimal `Emi|CA|...` emissions, harmonizes and infills them, runs MAGICC through `runOpenSCM.py` with the single-set drawnset, and maps the results to those GAMS names. It also writes the CO2 concentration as `p15_co2_conc`, which no GAMS code reads.

GAMS holds `pm_globalMeanTemperature` constant after 2100, although the interim run delivers it up to 2250. With `cm_magicc_calibrateTemperature2000 = HADCRUT4`, temperature is then shifted so the 2011 to 2020 anomaly equals 1.09 K, which is a different calibration from report mode. The default, `uncalibrated`, skips this shift. Sea-level rise arrives in mm and is converted to m, held constant after 2250, and, with `HADCRUT4`, shifted so that it is 0.2 m in 2018. A forcing-target run (`cm_iterative_target_adj = 2`, `cm_emiscen = 9`) then multiplies the carbon price between iterations by the ratio of achieved to target forcing (each minus an offset, raised to the power 1.2), and holds the price after 2110 at its 2110 value.

### The temperature impulse response function

The TIRF, `pm_temperatureImpulseResponseCO2(tall,tall)` in K per GtCO2, measures how much an extra tonne of CO2 in a pulse year warms each later response year. It exists for the damage modules, which need the marginal temperature effect of emissions. It is built by `climateAssessmentImpulseResponse.R` as a finite difference: a baseline run against a run with a 1 GtC pulse added to energy CO2 in a chosen year, for the pulse years 2020, 2030, …, 2110 and 2130, with the difference divided by the pulse size. It does not harmonize or infill again; it reuses the `..._harmonized_infilled.csv` of the interim run of the same iteration. Emissions after 2100 are held at their 2100 level, and the pulse runs end in 2200. The 2020 response, shifted back ten years, stands in for a 2010 pulse. The response of the 2130 pulse is copied to a pulse in 2250, and all other pulse years are interpolated, so pulses after 2100 only get 70 to 90 years of response. See [tutorial 21](21_SocialCostOfCarbon.md) for what this means for the social cost of carbon. The pulse goes on energy CO2, not land use, to avoid spurious regrowth. It is rebuilt after iterations 2 to 10, then after every fifth iteration, gated by `cm_magicc_temperatureImpulseResponse`, and written to `p15_impulse.gdx`. With `cm_SLR = on`, the same pulse runs also give the sea-level impulse response `pm_slrImpulseResponseCO2`, in m per GtCO2. Like the interim run, it uses the single-set drawnset, so the TIRF is a single-parameter-set finite difference, not an ensemble.

## R7. Writing results back into REMIND

[R4](#r4-inside-climate-assessment-from-raw-runs-to-reported-outcomes) is the postprocessing inside `climate-assessment`. This is the REMIND-side step that lands results where REMIND reads them.

### Weight by mode

- Every coupling iteration does a light write-back: map a few quantities to a small gdx for the solver.
- The heavy write-back happens once, in report mode.
- The impulse response is written on its own schedule.

### Report mode

In `MAGICC7_AR6.R`: read `..._IAMC_climateassessment.xlsx`; take the mif's periods from its header; `cleanUpClimateAssessment` filters to those periods, interpolates gaps, and renames `AR6 climate diagnostics|` to `MAGICC7 AR6|` while stripping the model-version tag; `appendClimateAssessmentToMif` drops stale climate rows and appends; `deletePlus` rewrites the `_withoutPlus.mif` copy so it holds the climate rows too. The mif now holds economic and climate variables together.

### Coupled mode

The interim script maps `Surface Air Temperature Change` to `pm_globalMeanTemperature`, anthropogenic forcing to `p15_forc_magicc`, the CO2 concentration to `p15_co2_conc`, and, if MAGICC reported it, `Sea Level Rise` to `pm_globalMeanSLR`. It writes them to `p15_climate.gdx`, which the solver loads next pass. The impulse script writes the TIRF, and the sea-level impulse response if reported, to `p15_impulse.gdx`.

### Reference periods, three not to confuse

- Harmonization anchor, 2015, an emissions reference.
- Report-mode temperature recalibration, 0.85 K over 1850 to 1900 against 1995 to 2014, the AR6 convention, see [R4](#r4-inside-climate-assessment-from-raw-runs-to-reported-outcomes) step 2.
- Coupled-mode temperature recalibration, 1.09 K over 2011 to 2020, only with `cm_magicc_calibrateTemperature2000 = HADCRUT4`.

The two temperature recalibrations differ by design, and the coupled one is optional. The report value is for reporting against AR6. The coupled value, raw MAGICC output of a single parameter set, held after 2100 and shifted only with `HADCRUT4`, is what the damage and target logic actually use, so `pm_globalMeanTemperature` is not the same number as the reported `MAGICC7 AR6|Surface Temperature (GSAT)`.

## R8. How REMIND uses the climate quantities

This closes the loop. Temperature, forcing, sea-level rise, and the two impulse responses cross from the climate side into the GAMS optimization, read at the start of the next iteration.

### Temperature becomes economic damage

The `50_damages` realizations turn `pm_globalMeanTemperature` into a damage factor, a fraction of GDP lost to warming. COACCH, for example, fits a quadratic, `p50_damage = c0 * (c1/100 * (T - 0.6) + c2/100 * (T - 0.6)^2)`, and forms `pm_damage` as a factor on regional `pm_GDPGross`. It also forms `pm_damageMarginal`, the derivative with respect to temperature. On its own this is passive, output falls but emissions are not yet priced.

### Sea-level rise becomes coastal damage

With `cm_SLR = on`, `50_damages/ACCREU` turns `pm_globalMeanSLR` into a separate sea-level damage, a power law in the rise since 2020, alongside the temperature damage. `51_internalizeDamages/ACCREUitr` adds the matching term to the social cost of carbon: the sea-level impulse response times the marginal sea-level damage. All other realizations ignore sea-level rise.

### The impulse response becomes the carbon price

The `51_internalizeDamages` realizations close the loop and are the direct consumer of the TIRF. They combine the TIRF with the marginal damage per degree from `50_damages`, discount the result, and sum it to the social cost of carbon, which is imposed as the carbon price `pm_taxCO2eqSCC`. The equation, the summation window and the differences between realizations are in [tutorial 21](21_SocialCostOfCarbon.md).

### Forcing and temperature drive target seeking

For target runs, `45_carbonprice/temperatureNotToExceed` sets a price from a first-order condition so peak `pm_globalMeanTemperature` stays under `cm_carbonprice_temperatureLimit`, and the `15_climate` adjustment scales the tax toward a forcing target using `p15_forc_magicc`.

### What the realizations achieve

- `50_damages` makes warming economically visible. Passive.
- `51_internalizeDamages` prices the externality, turning marginal damage into a carbon price, the social cost of carbon. This is the cost-benefit machinery and the TIRF's reason to exist.
- `45_carbonprice/temperatureNotToExceed` and the `15_climate` budget adjustment enforce a guardrail or target instead of, or alongside, cost-benefit.

## R9. Appendix: every emission variable

Read from a real report-mode run, so it reflects behaviour, not only configuration (last checked in December 2026 with `climate-assessment` 0.1.4a0+remind.020). Status is one of Harmonized (REMIND reports it, anchored and carried), Infilled (REMIND does not report it, estimated from energy-and-industrial CO2), or Dropped (REMIND reports it, but `climate-assessment` cannot use it). Names drop the leading `Emissions|`. Sources are report-mode `AR6` names.

### Carbon dioxide

| Species | REMIND source | Status | Method |
| --- | --- | --- | --- |
| CO2, total | `Emi\|CO2\|w/ Bunkers` | removed by the input check, before harmonization | none |
| CO2\|Energy and Industrial Processes | `Emi\|CO2\|w/ Bunkers\|Energy and Industrial Processes` | Harmonized | `reduce_ratio_2080` |
| CO2\|AFOLU | `Emi\|CO2\|+\|Land-Use Change` | Harmonized | `reduce_offset_2150_cov` |

### Methane, nitrous oxide, reactive gases, aerosols

| Species | REMIND source | Status | Method |
| --- | --- | --- | --- |
| CH4 | `Emi\|CH4` | Harmonized | aneris tree |
| N2O | `Emi\|N2O` | Harmonized | aneris tree |
| BC | `Emi\|BC\|w/ Bunkers` | Harmonized | aneris tree |
| NH3 | `Emi\|NH3\|w/ Bunkers` | Harmonized | aneris tree |
| NOx | `Emi\|NOx\|w/ Bunkers` | Harmonized | aneris tree |
| Sulfur | `Emi\|SO2\|w/ Bunkers` | Harmonized | aneris tree |
| CO | `Emi\|CO\|w/ Bunkers` | Harmonized | `reduce_ratio_2150_cov` |
| OC | `Emi\|OC\|w/ Bunkers` | Harmonized | `reduce_ratio_2150_cov` |
| VOC | `Emi\|VOC\|w/ Bunkers` | Harmonized | `reduce_ratio_2150_cov` |

Missing instances are infilled with Quantile Rolling Windows.

### Fluorinated gases

| Species | REMIND source | Status | Method |
| --- | --- | --- | --- |
| F-Gases, basket | `Emi\|GHG\|+\|F-Gases` | Harmonized | `constant_ratio` |
| HFC, basket | `Emi\|HFC` | Harmonized | `constant_ratio` |
| HFC125, 134a, 143a, 227ea, 23, 32, 43-10 | `Emi\|HFC\|...` | Harmonized | `constant_ratio` |
| SF6 | `Emi\|SF6` | Harmonized | `constant_ratio` |
| PFC, basket | `Emi\|PFC` | Harmonized | `reduce_ratio_2150_cov` |
| PFC\|CF4, C2F6, C6F14 | `Emi\|CF4`, `Emi\|C2F6`, `Emi\|C6F14` | Harmonized | `reduce_ratio_2150_cov` |
| HFC245fa | `Emi\|HFC\|HFC245fa` | Dropped | none |

### Never reported by REMIND, infilled from energy-and-industrial CO2

Other PFCs C3F8, C4F10, C5F12, C7F16, C8F18, cC4F8. Montreal and ozone gases CCl4, CFC11, CFC12, CFC113, CFC114, CFC115, CH2Cl2, CH3Br, CH3CCl3, CH3Cl, CHCl3, HCFC22, HCFC141b, HCFC142b, Halon1202, Halon1211, Halon1301, Halon2402. Minor others NF3, SO2F2, and HFCs 152a, 236fa, 245ca, 365mfc. All except HFC245ca are infilled from the CMIP6 SSP file shipped with `climate-assessment`, not from the AR6 infiller database (see [R2](#r2-harmonization-and-infilling)).

### Two quirks

1. **CO2 total** never reaches MAGICC. Because REMIND reports both sectors, `check_reported_co2` removes the total before harmonization. MAGICC takes the two sectors, and the infilling lead is energy-and-industrial CO2.
2. **HFC245fa** goes by a different name inside `climate-assessment`, which calls it HFC245ca. It infills HFC245ca and renames it to HFC245fa when it writes the MAGICC input. REMIND's own `Emi|HFC|HFC245fa` is never read, so MAGICC gets the infilled value in place of REMIND's. The effect is negligible: HFC245fa is below 0.1 % of total GHG emissions in CO2 equivalents.

## R10. Appendix: debugging the climate step

### Where the files are

All three drivers log to `log_climate.txt` in the run folder. The log is appended to, never overwritten, and holds each Python command as it was run (the line after `condaRun -- About to run`), the `MAGICC_*` variables it was run with, and the full Python output, including tracebacks. Start there.

Intermediate files go to `climate-assessment-data/` in the run folder. Their names start with a mode prefix and the scenario name `<scen>`: `ar6_climate_assessment_` (report mode), `ar6_iteration_` (interim run), and `ar6_emissions_impulse_` (impulse run).

| Step | Report mode | Interim run | Impulse run |
| --- | --- | --- | --- |
| REMIND emissions, as handed to `climate-assessment` | `<prefix><scen>.csv` | same | none |
| Lead variable check | `…_checkedinput_lead.csv` | same | none |
| Harmonized and infilled | `…_harmonized_infilled.csv` (and `.xlsx`) | same | `…_harmonized_infilled.csv`: the interim run's file, extended to 2200, as 22 pulse scenarios |
| Emissions as MAGICC gets them | none | `…_harmonized_infilled_extrapolated.csv`, held constant to 2250 | same, to 2200 |
| MAGICC output | `…_IAMC_climateassessment.xlsx` (percentiles), `…_rawoutput.xlsx` (every parameter set) | `…_IAMC_climateassessment.xlsx`, raw, one parameter set | same, 22 scenarios |
| Handed to REMIND | rows in `REMIND_generic_<scen>.mif` | `p15_climate.gdx` | `p15_impulse.gdx` |

Three things to know when reading them:

- **Only the last climate iteration is on disk.** The file names carry no iteration number, so each interim and impulse run overwrites the files of the previous one, and `fulldata_postsolve.gdx`, the input of the interim run, is overwritten in every iteration too. `climate_assessment_archive` would keep a tar per call, but at the time of writing it crashes the interim run (`associateVariablesAndFiles` is not defined in `climateAssessmentInterimRun.R`).
- **A rejected scenario leaves a file, not an error.** If `climate-assessment` rejects the emissions, it writes `…_excluded_scenarios_<reason>.csv` (reasons: `noconfidence`, `noCO2orCO2EnIPreported`, `toofarfromhistorical`, `unexpectednegatives`) and produces no output. The driver only notices the missing output and stops with `Climate assessment output file not found`.
- **`climate-assessment-data/workers/`** holds the per-worker copies of MAGICC while it runs. The drivers remove the folder only if it is empty, so content left there means MAGICC died mid-run.

### Rerunning a step by hand

Rerun in the environment the run used. On the PIK cluster that is the piam-apptainer shell, started in the run folder so that its `.Rprofile` loads the run's own `renv` library.

- **Report mode** reads only the mif, so it can be rerun at any time, for example with `Rscript output.R` and `MAGICC7_AR6` selected. It replaces the climate rows already in the mif rather than duplicating them.
- **An interim or impulse run** can be rerun from the run folder with `Rscript climateAssessmentInterimRun.R` (needs `fulldata_postsolve.gdx`) or `Rscript climateAssessmentImpulseResponse.R` (needs the interim run's `…_harmonized_infilled.csv`). Both overwrite `p15_climate.gdx` or `p15_impulse.gdx`.
- **A single Python step**, to try another parameter set or output variable for instance: copy `climate-assessment-data/` to a scratch folder, set the three variables, and paste the command from `log_climate.txt` with its paths pointed at the copy:

```bash
export MAGICC_EXECUTABLE_7=<climate_assessment_magicc_bin from cfg.txt>
export MAGICC_WORKER_ROOT_DIR=<scratch>/workers   # must exist
export MAGICC_WORKER_NUMBER=1
<command from log_climate.txt>
```

`runOpenSCM.py` writes its output next to its input file, and `ca-harmonize-infill` and `ca-run-climate` into the folder given as their second argument, so with the copy nothing in the run folder changes.

### Common problems

MAGICC's own messages reach `log_climate.txt` only through pymagicc warnings and openscm-runner's `magicc run failed: b'…'` lines; search for `<FATAL>`, `<ERROR>`, `Fortran runtime error`, and `STOP 1`. A `<FATAL>` followed by `STOP 1` is MAGICC refusing a setup on purpose. A `Fortran runtime error: Index …` is an array index out of bounds, a MAGICC bug or a setting the build was not made for.

Most errors below come from a MAGICC binary, a parameter set, and a Python environment that do not belong together. Check `climate_assessment_magicc_bin`, the parameter set file, and `pythonPath` in `cfg.txt` first.

| Symptom | Cause | What to do |
| --- | --- | --- |
| Different climate outcomes for the same emissions and parameter set, no error | MAGICC is deterministic, so the fault is in the orchestration: shared files changed under the run. Older Python environments write their emission files into the shared MAGICC install, where concurrent runs overwrite each other; this is how impulse baselines get corrupted. Edits to the shared install change everyone's results. | Use the default `pythonPath`. Compare the inputs MAGICC actually got. |
| Report mode works, but `<FATAL> NaN forcing found. Terminating` and `STOP 1` appear, inside `magicc run failed` lines | Extreme parameter sets make the forcing blow up, depending on the scenario. openscm-runner drops these members without notice, typically about 11 of the 600, so percentiles cover fewer members. | Count `magicc run failed` in the log. |
| `Climate assessment output file not found` | The end of a chain, not the cause: a Python step produced no output. | Look for the traceback earlier in the log, and for `…_excluded_scenarios_….csv` (see above). |
| `Done with harmonization` right after a traceback | When conda is loaded with `module load`, the driver checks only the exit status of the final `module unload`, so a failed Python step looks successful. | Trust the log text, not the "Done" lines. |
| `ValueError: No runs to append` | Every MAGICC run of the call failed. Coupled mode uses one parameter set, so any MAGICC failure ends here. | The cause is the MAGICC message just above it. |
| `AssertionError: <MAGICC version>` in `get_magicc7_configurations` | `climate-assessment` checks the MAGICC version. Report mode passes the binary's version, so this points at a binary and environment that do not belong together. | Check `climate_assessment_magicc_bin` and `pythonPath`. |
| `[read_allcfg] <FATAL> Invalid line in namelist MAGTUNE_PYMAGICC.CFG: <key> = …`, then `STOP 1` | The parameter set holds a key the binary does not know, typically an SLR parameter set used with a binary that lacks those parameters. If the key reads `configurations(1)%nml_allcfgs%…`, the parameter set file has the wrong JSON layout. | Use a parameter set made for the binary, in the `{"configurations": [{"nml_allcfgs": …}]}` layout. |
| `[find_file] <WARNING> Could not find a file named ….IN`, then `[READDATA] <ERROR> Could not find file` | The parameter set names a MAGICC input file the build does not ship. File names are case-sensitive: `…_LOW.IN` is not `…_low.IN`. The run may still complete. | Compare the file name with the build's `run/` folder. |
| `Fortran runtime error: Index '-2001' of dimension 1 of array 'slr_ais_sid_contribution' below lower bound of 1` | An early SLR build defaults the `SLR_AIS_*_STARTYEAR` parameters to 0. | Set them to 2002, or use the current SLR build. |
| `Fortran runtime error: Bad unit number in OPEN statement` in `output_ascii.f90`, then `No runs to append` | A bug in older binaries of the SLR build, fixed since. The fixed binary reports the same version string. | Use the current SLR binary; check its date, not its version. |

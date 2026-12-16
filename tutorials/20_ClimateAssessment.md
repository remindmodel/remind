# Climate assessment in REMIND: MAGICC7 and the `15_climate` module

Authors: Tonn Rüter, 11.12.2026

How a REMIND run turns its emissions into climate outcomes with the `climate-assessment` package and the MAGICC7 climate emulator, how those outcomes are reported, and how they feed back into the optimization.

This page assumes you know REMIND, GAMS, and R at a surface level. It does not re-explain gdx files, magclass objects, Nash iterations, or module realizations. It does gloss the climate-pipeline-specific terms (harmonization, infilling, drawnset, SCEN7, TIRF, GSAT) on first use.

The top is an overview and use cases for getting started. The bottom is a reference, R1 to R11, for the detail. The overview links down where it skips something.

## Table of contents

Overview
- [In one picture](#in-one-picture)
- [The four stages, and the feedback loop](#the-four-stages-and-the-feedback-loop)
- [Report mode versus iteration mode](#report-mode-versus-iteration-mode)

Use cases
- [A. Report climate outcomes for a run](#a-report-climate-outcomes-for-a-run)
- [B. Run with climate feedback: damages and the social cost of carbon](#b-run-with-climate-feedback-damages-and-the-social-cost-of-carbon)
- [C. Run to a climate target](#c-run-to-a-climate-target)

Setup
- [How it is triggered](#how-it-is-triggered)
- [How it is configured](#how-it-is-configured)

Reference
- [R1. The REMIND reporting system and where MAGICC7_AR6.R fits](#r1-the-remind-reporting-system-and-where-magicc7_ar6r-fits)
- [R2. Emission inputs to climate assessment](#r2-emission-inputs-to-climate-assessment)
- [R3. Harmonization and infilling](#r3-harmonization-and-infilling)
- [R4. Emulation: openscm-runner and MAGICC](#r4-emulation-openscm-runner-and-magicc)
- [R5. Inside climate-assessment: from raw runs to reported outcomes](#r5-inside-climate-assessment-from-raw-runs-to-reported-outcomes)
- [R6. The climate outcomes](#r6-the-climate-outcomes)
- [R7. Coupling, interim runs, and the impulse response](#r7-coupling-interim-runs-and-the-impulse-response)
- [R8. Writing results back into REMIND](#r8-writing-results-back-into-remind)
- [R9. How REMIND uses the climate quantities](#r9-how-remind-uses-the-climate-quantities)
- [R10. Appendix: every emission variable](#r10-appendix-every-emission-variable)
- [R11. Appendix: parameter files and MAGICC input and output](#r11-appendix-parameter-files-and-magicc-input-and-output)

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

1. **Emissions.** REMIND reports emissions, mapped to IAMC names. See [R2](#r2-emission-inputs-to-climate-assessment).
2. **Harmonization and infilling.** Emissions are anchored to a shared history and completed to MAGICC's full gas list. See [R3](#r3-harmonization-and-infilling).
3. **Emulation.** MAGICC7 runs over a parameter ensemble, then `climate-assessment` recalibrates and reduces the ensemble to reported outcomes. See [R4](#r4-emulation-openscm-runner-and-magicc) and [R5](#r5-inside-climate-assessment-from-raw-runs-to-reported-outcomes).
4. **Reporting.** The outcomes are appended to the mif. See [R8](#r8-writing-results-back-into-remind).

The reason the pipeline exists at all is the feedback loop. In coupled runs the climate step runs inside the solve, and its temperature, forcing, and impulse response drive damages, the carbon price, and target seeking. See [R9](#r9-how-remind-uses-the-climate-quantities). If you only read one reference section to understand the why, read R9.

## Report mode versus iteration mode

The same tools run two ways, and the split governs almost everything.

- **Report mode** is an output script, `MAGICC7_AR6.R`, run after the solve. It produces the reported outcomes using the full 600-member drawnset. The drawnset is the calibrated ensemble of MAGICC parameter sets.
- **Iteration mode** is driven from GAMS `postsolve.gms` during the solve, through `climateAssessmentInterimRun.R`. It runs a single parameter set for speed and feeds two quantities back into the optimization.

Impulse mode is a variant of iteration mode that builds the temperature impulse response. See [R7](#r7-coupling-interim-runs-and-the-impulse-response).

---

# Use cases

## A. Report climate outcomes for a run

The default. You want MAGICC temperature, forcing, concentrations, and probabilities reported next to the economic results.

- **Switched on by** listing `MAGICC7_AR6` in `cfg$output`. After the solve, `output.R` runs it.
- **You get** the full outcome set at many percentiles, appended to the mif under the prefix `MAGICC7 AR6|`. See [R6](#r6-the-climate-outcomes).
- **Detail** in [R1](#r1-the-remind-reporting-system-and-where-magicc7_ar6r-fits), [R4](#r4-emulation-openscm-runner-and-magicc), [R5](#r5-inside-climate-assessment-from-raw-runs-to-reported-outcomes), [R8](#r8-writing-results-back-into-remind).

## B. Run with climate feedback: damages and the social cost of carbon

A cost-benefit or social-optimal run, where warming costs the economy and emissions are priced at their own future damage.

- **Switched on by** the `magicc7_ar6` climate realization, a `50_damages` realization plus the matching `51_internalizeDamages` realization, and the TIRF switch. See [How it is triggered](#how-it-is-triggered) and [tutorial 21](21_SocialCostOfCarbon.md#how-to-switch-it-on).
- **You get** temperature-driven damages on output, and a carbon price equal to the social cost of carbon, recomputed each iteration. See [R9](#r9-how-remind-uses-the-climate-quantities).
- **Detail** in [R7](#r7-coupling-interim-runs-and-the-impulse-response) and [R9](#r9-how-remind-uses-the-climate-quantities).

## C. Run to a climate target

A run that holds a forcing or peak-temperature target rather than optimizing cost against benefit.

- **Switched on by** the `magicc7_ar6` climate realization together with either `45_carbonprice/temperatureNotToExceed` (needs `cm_magicc_temperatureImpulseResponse = on`; `main.gms` marks it "test and verify before using it"), or the `15_climate` forcing-target adjustment (`cm_iterative_target_adj = 2` with `cm_emiscen = 9`).
- **You get** a carbon price nudged between iterations until the forcing or temperature target is met.
- **Detail** in [R7](#r7-coupling-interim-runs-and-the-impulse-response) and [R9](#r9-how-remind-uses-the-climate-quantities).

To broaden the reported variable set, for example sea level rise, is not a separate use case. It is a reporting configuration, covered under [config profiles](#how-it-is-configured).

---

# Setup

## How it is triggered

- **Report mode** is triggered by `cfg$output`. With `MAGICC7_AR6` listed, `output.R` runs it after the solve. It depends on the mif, so `reporting` must come earlier in the vector.
- **Coupled mode** is triggered by the `15_climate` module using its `magicc7_ar6` realization (`cfg$gms$climate <- "magicc7_ar6"`; the default is `off`). Its `postsolve.gms` runs `climateAssessmentInterimRun.R` from the second iteration onward.
- **The impulse response** is an extra in-loop step, gated by `cm_magicc_temperatureImpulseResponse` (default `off`, adds about 10 minutes of runtime). Target seeking is controlled by `cm_iterative_target_adj` and `cm_emiscen`.

## How it is configured

Settings live in `default.cfg` and are read into `cfg` by `climateAssessmentConfig` when the climate step starts.

| Key in `default.cfg` | Controls | Default |
| --- | --- | --- |
| `climate_assessment_infiller_db` | the infiller database for missing gases | the vetted AR6 infiller database |
| `climate_assessment_magicc_bin` | the MAGICC binary | MAGICC v7.5.3 |
| `climate_assessment_magicc_prob_file_reporting` | the drawnset for report mode | full drawnset, 600 sets |
| `climate_assessment_magicc_prob_file_iteration` | the drawnset for coupled mode | a single-set file |
| `climate_assessment_archive` | whether to tar the climate data | `FALSE` |
| `climate_assessment_magicc_extra_config` | profile: raw MAGICC variables to write | empty, AR6 default |
| `climate_assessment_output_variables_file` | profile: variables to collect back | empty |
| `climate_assessment_variable_definitions_file` | profile: final names and units | empty |
| `pythonPath` | the conda env with `climate-assessment` | the cluster env |

### Config profiles

The last three keys form a profile, a matched trio that lets REMIND report a wider MAGICC variable set without touching Python. Empty keys give the built-in AR6 set.

| Profile file | Emulator flag | Effect |
| --- | --- | --- |
| `..._magicc_extra_config.json` | `--magicc-extra-config` | sets MAGICC `out_dynamic_vars`, the raw `DAT_*` variables to write |
| `..._output_variables_report.json` | `--output-variables-file` | the variables `climate-assessment` collects back from openscm-runner |
| `..._variable_definitions.csv` | `--variable-definitions-file` | the final name and unit for each collected variable |

A variable must appear in all three. Two profiles ship with `remindClimateAssessment` under `inst/variableProfiles/`: `pbo` (ocean pCO2 and stratospheric chlorine, standard MAGICC) and `slr` (sea-level rise, needs an SLR-capable MAGICC build and matching parameter set). Enabling `slr` also means pointing `climate_assessment_magicc_bin` and `pythonPath` at a compatible build and environment.

### How REMIND invokes the tools

Report mode calls the installed console commands `ca-harmonize-infill` then `ca-run-climate`. Runs before September 2026 called loose `run_harm_inf.py` and `run_clim.py` scripts instead. Either way REMIND runs only those two steps. It never runs the optional categorisation command that `climate-assessment` also provides. See the note at the end of [R5](#r5-inside-climate-assessment-from-raw-runs-to-reported-outcomes).

---

# Reference

## R1. The REMIND reporting system and where MAGICC7_AR6.R fits

REMIND results are produced after the solve by output scripts, not by the solve itself. The driver is `output.R`, run as `Rscript output.R --comp=single`. It reads `cfg$output`, a vector of script names, and for each one runs `scripts/output/single/<name>.R` against the run directory. `runSingle` either sources the script in-process into a temporary environment or launches it as its own `Rscript scripts/output/single/<name>.R --outputdir=<dir>`. Each script guards its argument parsing on `source_include`, so it also runs standalone.

Order in `cfg$output` is load-bearing:

```r
cfg$output <- c("reporting", "reportCEScalib", "MAGICC7_AR6", "fixOnRef", ...)
```

`reporting` builds the mif. `MAGICC7_AR6` runs later and reads it.

### How reporting builds the mif

The `reporting` script calls `remind2::convGDX2MIF(gdx, file = REMIND_generic_<scenario>.mif, ...)`. convGDX2MIF is an accumulator. It mbinds the output of each `report*()` function onto one magclass object:

```r
output <- mbind(output, reportMacroEconomy(gdx, ...))
output <- mbind(output, reportPE(gdx, ...))
output <- mbind(output, reportFE(gdx, ...))
...
output <- mbind(output, reportEmi(gdx, output, ...))                   # reuses reportFE output
output <- mbind(output, reportEmiForClimateAssessment(gdx, output, ...))
...
write.report(output, file = ..., ndigit = 7)
```

Each `report*()` reads `vm_*` and `pm_*` symbols from the gdx with `gdx2::readGDX`, converts units, aggregates to the reporting regions and time set, and returns a magclass object whose third dimension holds variables named `Name (unit)`. Reporters that reuse quantities built earlier take the accumulated `output` as an argument, which is why `reportEmi` is passed `output` and runs after `reportFE`. `write.report` serializes to the mif, the semicolon-separated IAMC table with columns Model, Scenario, Region, Variable, Unit, then one column per year. The `+` tokens in some variable names encode the summation hierarchy. `piamutils::deletePlus` writes a copy without them, `REMIND_generic_<scenario>_withoutPlus.mif`.

For climate, the relevant reporters are `reportEmi` (the main `Emi|...` tree), `reportAirPollutantEmissions` (BC, OC, SO2, NOx, CO, VOC, NH3), and `reportEmiForClimateAssessment` (a dedicated minimal `Emi|CA|...` set). See [R2](#r2-emission-inputs-to-climate-assessment).

### What MAGICC7_AR6.R is, and is not

MAGICC7_AR6.R is just another single output script. It does not run inside the solve, and it does not run MAGICC inside R. It orchestrates the external `climate-assessment` pipeline and folds the result back into the mif that `reporting` already wrote. Its shape:

1. `cfg <- climateAssessmentConfig(outputDir, "report")`, which collects paths, the conda env, the MAGICC binary, the infiller database, and the drawnset, and queries the MAGICC version.
2. read `REMIND_generic_<scenario>.mif`, pull the climate-relevant emissions with `emissionDataForClimateAssessment`, and write the climate-assessment input csv.
3. `condaRun` the two console commands, `ca-harmonize-infill` then `ca-run-climate`, in the run's conda env, with MAGICC worker environment variables set.
4. read the climate-assessment output, clean and rename it with `cleanUpClimateAssessment`, and append it to the same mif with `appendClimateAssessmentToMif`.

So MAGICC7_AR6.R is the report-mode entry point, strictly downstream of the gdx and the mif. The in-loop coupling is a different mechanism, described in [R7](#r7-coupling-interim-runs-and-the-impulse-response): there GAMS `15_climate/postsolve.gms` calls `climateAssessmentInterimRun.R`, staged in the run directory, during the solve, rather than as an output script after it.

## R2. Emission inputs to climate assessment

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

Both paths submit three CO2 series: total, energy-and-industrial, and AFOLU. The next stage keeps only the two sectors (see [R3](#r3-harmonization-and-infilling)). The full variable-by-variable source, status, and method is in [R10](#r10-appendix-every-emission-variable).

## R3. Harmonization and infilling

One command, `ca-harmonize-infill`, runs two steps.

**Harmonization** anchors each scenario's emissions to a shared history in a base year, then blends back to the model trajectory, so later climate results reflect the scenario and not reporting differences in the recent past. The base year is 2015. The engine is `aneris`, called as `aneris.convenience.harmonise_all` once per scenario. Before harmonizing, the emissions are interpolated onto annual steps from 2015 to 2100, so the harmonized and infilled emissions end in 2100; any later year is an extrapolation made downstream (see [R4](#r4-emulation-openscm-runner-and-magicc)). Only the species in `HARMONIZATION_VARIABLES` that are present in the input are harmonized. Each species uses either an explicit override method or the aneris decision tree.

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

## R4. Emulation: openscm-runner and MAGICC

Report mode calls `ca-run-climate`, whose entry point `clim_cli` calls `climate_assessment` in `climate/__init__.py`. Coupled mode calls the lighter `runOpenSCM.py` in `remindClimateAssessment`. Both reach `openscm_runner.run` for the MAGICC7 model. openscm-runner is a thin wrapper over reduced-complexity climate models. It does not contain MAGICC. It launches the external binary and collects results through `pymagicc`, the Python interface to MAGICC's native files.

MAGICC runs once per parameter set. Report mode runs the full 600-set drawnset and summarizes a spread. Coupled mode runs a single set. Report-mode runs span 1750 to 2105 (the `climate-assessment` default); the interim runs of coupled mode go to 2250 (`--endyear 2250` in `climateAssessmentInterimRun.R`) and the impulse runs to 2200. Since the harmonized and infilled emissions end in 2100 ([R3](#r3-harmonization-and-infilling)), `runOpenSCM.py` holds every species constant at its 2100 value up to the end year (it writes the result to `..._harmonized_infilled_extrapolated.csv`).

In report mode each run emits temperature, forcing, ocean heat uptake, CO2, CH4, and N2O concentrations, the atmosphere-to-land and atmosphere-to-ocean carbon fluxes, and the permafrost feedback, configured in `get_magicc7_configurations`. Coupled mode asks only for four: `Surface Air Temperature Change`, `Effective Radiative Forcing|Anthropogenic`, `Net Atmosphere to Land Flux|CO2`, and `Atmospheric Concentrations|CO2` (the default list in `runOpenSCM.py`). Coupled mode also skips all of [R5](#r5-inside-climate-assessment-from-raw-runs-to-reported-outcomes): `runOpenSCM.py` writes the raw MAGICC output, with no recalibration and no percentiles.

Runs are spread over workers, each a copy of the MAGICC binary in its own directory. The R drivers set `MAGICC_EXECUTABLE_7`, `MAGICC_WORKER_ROOT_DIR`, and `MAGICC_WORKER_NUMBER`. The file contract is in [R11](#r11-appendix-parameter-files-and-magicc-input-and-output).

## R5. Inside climate-assessment: from raw runs to reported outcomes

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
- The REMIND side then renames and appends, which is [R8](#r8-writing-results-back-into-remind).

## R6. The climate outcomes

The reported outcomes carry the fixed prefix `AR6 climate diagnostics`, a tag, not a meaning. Each is a yearly series at the percentiles from [R5](#r5-inside-climate-assessment-from-raw-runs-to-reported-outcomes).

- **Surface temperature** in Kelvin, as an anomaly. A raw GSAT, a recalibrated GSAT, and a raw GMST, which blends sea surface and land air temperature (GMST is not recalibrated).
- **Effective radiative forcing** in W/m^2, total and by agent: CO2, CH4, N2O, ozone, aerosols, the fluorinated and Montreal gases, and summary baskets.
- **Atmospheric concentrations** of CO2, CH4, N2O.
- **Carbon cycle fluxes**, atmosphere to land and ocean, and the permafrost feedback.
- **Ocean heat uptake.**
- **Exceedance probabilities** for 1.5 to 5.0 degrees, as timeseries.

Peak warming, the year of peak warming, and the single-value exceedance probabilities are computed too, but they sit in the `meta` sheet and do not reach the mif.

Report mode appends the full set to the mif, for the years 2005 to 2100. The mif periods after 2100 (2110, 2130, 2150) are `NA` for every `MAGICC7 AR6|` variable, because `climate-assessment` cuts its output at 2100 ([R5](#r5-inside-climate-assessment-from-raw-runs-to-reported-outcomes) step 3). Coupled mode pulls only two, temperature and anthropogenic forcing.

## R7. Coupling, interim runs, and the impulse response

Coupled mode runs the climate step inside the solve, from `remind/modules/15_climate/magicc7_ar6/postsolve.gms`, from the second iteration onward. It unloads `fulldata_postsolve.gdx`, runs `climateAssessmentInterimRun.R`, and loads back `p15_forc_magicc` and `pm_globalMeanTemperature`. The interim script builds the minimal `Emi|CA|...` emissions, harmonizes and infills them, runs MAGICC through `runOpenSCM.py` with the single-set drawnset, and maps the two quantities to those GAMS names.

GAMS holds `pm_globalMeanTemperature` constant after 2100, although the interim run delivers it up to 2250. With `cm_magicc_calibrateTemperature2000 = HADCRUT4`, temperature is then shifted so the 2006 to 2015 anomaly equals 0.97 K, which is a different calibration from report mode. The default, `uncalibrated`, skips this shift. A forcing-target run (`cm_iterative_target_adj = 2`, `cm_emiscen = 9`) then multiplies the carbon price between iterations by the ratio of achieved to target forcing (each minus an offset, raised to the power 1.2), and holds the price after 2110 at its 2110 value.

### The temperature impulse response function

The TIRF, `pm_temperatureImpulseResponseCO2(tall,tall)` in K per GtCO2, measures how much an extra tonne of CO2 in a pulse year warms each later response year. It exists for the damage modules, which need the marginal temperature effect of emissions. It is built by `climateAssessmentImpulseResponse.R` as a finite difference: a baseline run against a run with a 1 GtC pulse added to energy CO2 in a chosen year, for the pulse years 2020, 2030, …, 2110 and 2130, with the difference divided by the pulse size. It does not harmonize or infill again; it reuses the `..._harmonized_infilled.csv` of the interim run of the same iteration. Emissions after 2100 are held at their 2100 level, and the pulse runs end in 2200. The 2020 response, shifted back ten years, stands in for a 2010 pulse. The response of the 2130 pulse is copied to a pulse in 2250, and all other pulse years are interpolated, so pulses after 2100 only get 70 to 90 years of response. See [tutorial 21](21_SocialCostOfCarbon.md) for what this means for the social cost of carbon. The pulse goes on energy CO2, not land use, to avoid spurious regrowth. It is rebuilt after iterations 2 to 10, then after every fifth iteration, gated by `cm_magicc_temperatureImpulseResponse`, and written to `pm_magicc_temperatureImpulseResponse.gdx`. Like the interim run, it uses the single-set drawnset, so the TIRF is a single-parameter-set finite difference, not an ensemble.

## R8. Writing results back into REMIND

[R5](#r5-inside-climate-assessment-from-raw-runs-to-reported-outcomes) is the postprocessing inside `climate-assessment`. This is the REMIND-side step that lands results where REMIND reads them.

### Weight by mode

- Every coupling iteration does a light write-back: map two quantities to a small gdx for the solver.
- The heavy write-back happens once, in report mode.
- The impulse response is written on its own schedule.

### Report mode

In `MAGICC7_AR6.R`: read `..._IAMC_climateassessment.xlsx`; take the mif's periods from its header; `cleanUpClimateAssessment` filters to those periods, interpolates gaps, and renames `AR6 climate diagnostics|` to `MAGICC7 AR6|` while stripping the model-version tag; `appendClimateAssessmentToMif` drops stale climate rows and appends; `deletePlus` rewrites the `_withoutPlus.mif` copy so it holds the climate rows too. The mif now holds economic and climate variables together.

### Coupled mode

The interim script maps `Surface Air Temperature Change` to `pm_globalMeanTemperature` and anthropogenic forcing to `p15_forc_magicc`, and writes the gdx the solver loads next pass. The impulse script writes the TIRF gdx.

### Reference periods, three not to confuse

- Harmonization anchor, 2015, an emissions reference.
- Report-mode temperature recalibration, 0.85 K over 1850 to 1900 against 1995 to 2014, the AR6 convention, see [R5](#r5-inside-climate-assessment-from-raw-runs-to-reported-outcomes) step 2.
- Coupled-mode temperature recalibration, 0.97 K over 2006 to 2015, only with `cm_magicc_calibrateTemperature2000 = HADCRUT4`.

The two temperature recalibrations differ by design, and the coupled one is optional. The report value is for reporting against AR6. The coupled value, raw MAGICC output of a single parameter set, held after 2100 and shifted only with `HADCRUT4`, is what the damage and target logic actually use, so `pm_globalMeanTemperature` is not the same number as the reported `MAGICC7 AR6|Surface Temperature (GSAT)`.

## R9. How REMIND uses the climate quantities

This closes the loop. Three quantities cross from the climate side into the GAMS optimization, read at the start of the next iteration.

### Temperature becomes economic damage

The `50_damages` realizations turn `pm_globalMeanTemperature` into a damage factor, a fraction of GDP lost to warming. COACCH, for example, fits a quadratic, `p50_damage = c0 * (c1/100 * (T - 0.6) + c2/100 * (T - 0.6)^2)`, and forms `pm_damage` as a factor on regional `pm_GDPGross`. It also forms `pm_damageMarginal`, the derivative with respect to temperature. On its own this is passive, output falls but emissions are not yet priced.

### The impulse response becomes the carbon price

The `51_internalizeDamages` realizations close the loop and are the direct consumer of the TIRF. They combine the TIRF with the marginal damage per degree from `50_damages`, discount the result, and sum it to the social cost of carbon, which is imposed as the carbon price `pm_taxCO2eqSCC`. The equation, the summation window and the differences between realizations are in [tutorial 21](21_SocialCostOfCarbon.md).

### Forcing and temperature drive target seeking

For target runs, `45_carbonprice/temperatureNotToExceed` sets a price from a first-order condition so peak `pm_globalMeanTemperature` stays under `cm_carbonprice_temperatureLimit`, and the `15_climate` adjustment scales the tax toward a forcing target using `p15_forc_magicc`.

### What the realizations achieve

- `50_damages` makes warming economically visible. Passive.
- `51_internalizeDamages` prices the externality, turning marginal damage into a carbon price, the social cost of carbon. This is the cost-benefit machinery and the TIRF's reason to exist.
- `45_carbonprice/temperatureNotToExceed` and the `15_climate` budget adjustment enforce a guardrail or target instead of, or alongside, cost-benefit.

## R10. Appendix: every emission variable

Read from a real report-mode run, so it reflects behaviour, not only configuration (last checked in December 2026 with `climate-assessment` 0.1.4a0+remind.020 and piamInterfaces 0.66.0). Status is one of Harmonized (REMIND reports it, anchored and carried), Infilled (REMIND does not report it, estimated from energy-and-industrial CO2), or Infilled with the REMIND value unused (reported but under a name the harmonizer does not match). Names drop the leading `Emissions|`. Sources are report-mode `AR6` names.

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
| PFC\|CF4, C2F6, C6F14 | `Emi\|CF4`, etc., submitted as `Emissions\|CF4` | Infilled, REMIND value unused | RMS Closest |
| HFC245fa | `Emi\|HFC\|HFC245fa` | reported but dropped | none |

### Never reported by REMIND, infilled from energy-and-industrial CO2

Other PFCs C3F8, C4F10, C5F12, C7F16, C8F18, cC4F8. Montreal and ozone gases CCl4, CFC11, CFC12, CFC113, CFC114, CFC115, CH2Cl2, CH3Br, CH3CCl3, CH3Cl, CHCl3, HCFC22, HCFC141b, HCFC142b, Halon1202, Halon1211, Halon1301, Halon2402. Minor others NF3, SO2F2, and HFCs 152a, 236fa, 245ca, 365mfc. All except HFC245ca are infilled from the CMIP6 SSP file shipped with `climate-assessment`, not from the AR6 infiller database (see [R3](#r3-harmonization-and-infilling)).

### Three quirks

1. **CO2 total** never reaches MAGICC. Because REMIND reports both sectors, `check_reported_co2` removes the total before harmonization. MAGICC takes the two sectors, and the infilling lead is energy-and-industrial CO2.
2. **Individual PFCs.** REMIND submits `Emissions|CF4` and so on, but the harmonizer expects `Emissions|PFC|CF4`. The names do not match, so the reported values are dropped and the per-gas PFCs reaching MAGICC are infilled. The aggregate `Emissions|PFC` is harmonized, so the total is respected. This looks like an unintended naming mismatch (observed in October 2026, still the case in December 2026). The `climateassessment` mapping of iteration mode submits the same `Emissions|CF4` names, so coupled runs have the same quirk.
3. **HFC245fa** is reported but absent from the harmonizer's history, so it is dropped. The isomer HFC245ca, which REMIND does not report, is infilled instead.

## R11. Appendix: parameter files and MAGICC input and output

### Parameter files

The infiller database (see [R3](#r3-harmonization-and-infilling)), the drawnset of MAGICC parameter sets, the MAGICC binary, and an optional profile trio (see [config profiles](#how-it-is-configured)). Each drawnset entry is one MAGICC namelist configuration, with physical parameters such as climate sensitivity.

### Does each mode use all parameter sets

Each mode runs every set in its own file, and the files differ sharply. Report mode uses the reporting drawnset, 600 sets, and reports percentiles across them. Iteration and impulse mode use the iteration file, which holds a single set, so one MAGICC run per scenario and no spread. This is deliberate, the in-loop climate needs a fast central estimate. The count is not hard-coded; the driver counts configurations in the named file and passes that as `--num-cfgs`.

### What MAGICC consumes

Per run, openscm-runner and pymagicc prepare: a SCEN7 emissions file per scenario, with names and units mapped to MAGICC conventions, for example Sulfur to SOx and VOC to NMVOC; a namelist, one drawnset set plus a common block that enables the requested outputs and sets the span (1750 to 2105 in report mode; in coupled mode `runOpenSCM.py` sets only the end year, 2250 for interim runs and 2200 for impulse runs); and a per-worker copy of the MAGICC program folder.

### What MAGICC produces

Binary output per run, read back by pymagicc and collected by openscm-runner into one table. In report mode: temperature, the forcings, ocean heat uptake, the CO2, CH4, and N2O concentrations, the land and ocean carbon fluxes, and the permafrost feedback, which then enter [R5](#r5-inside-climate-assessment-from-raw-runs-to-reported-outcomes). In coupled mode: the four variables listed in [R4](#r4-emulation-openscm-runner-and-magicc), written as they are.

### Worker isolation

SCEN7 file names derive from scenario and model names and are not unique across concurrent runs. With a worker root set, each run stages its emissions in a fresh temporary subdirectory, so parallel runs do not clobber each other. Without one, the older shared location is used, the source of a past race condition.

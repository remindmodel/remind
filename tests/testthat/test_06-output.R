# |  (C) 2006-2024 Potsdam Institute for Climate Impact Research (PIK)
# |  authors, and contributors see CITATION.cff file. This file is part
# |  of REMIND and licensed under AGPL-3.0-or-later. Under Section 7 of
# |  AGPL-3.0, you are granted additional permissions described in the
# |  REMIND License Exception, version 1.0 (see LICENSE file).
# |  Contact: remind@pik-potsdam.de
skipIfPreviousFailed()

test_that("output.R -> compare -> compareScenarios2 works", {
  output <- localSystem2("Rscript", c(
    "output.R", "--comp=comparison", "--output=compareScenarios2", "--outputdirs=output/testOneRegi", "--sections=0",
    "--aliases=test", "--filename_prefix=TESTTHAT", "--profileNames=H12", "--slurmConfig=direct"
  ))
  printIfFailed(output)
  expectSuccessStatus(output)
  csfiles <- Sys.glob(file.path("..", "..", "output", "*TESTTHAT*"))
  expect_true(sum(grepl("compScen-TESTTHAT.*", csfiles)) >= 1)
})

test_that("cleanup compareScenarios2", {
  skipIfPreviousFailed()
  csfiles <- Sys.glob(file.path("..", "..", "output", "*TESTTHAT*"))
  expect_true(length(csfiles) >= 1)
  unlink(csfiles)
})

skipIfFast()

test_that("output.R -> single -> reporting works", {
  output <- localSystem2("Rscript", c("output.R", "--comp=single", "--output=reporting", "--outputdirs=output/testOneRegi",
                                      "--slurmConfig='--qos=priority --mem=8000 --wait --time=120'"))
  printIfFailed(output)
  expectSuccessStatus(output)
  remind_reporting_file <- "../../output/testOneRegi/REMIND_generic_testOneRegi.mif"
  expect_true(file.exists(remind_reporting_file))
  expect_no_warning(quitte::reportDuplicates(piamutils::deletePlus(quitte::read.quitte(remind_reporting_file, check.duplicates = FALSE))))
})

test_that("output.R -> single -> reportingLCOE works", {
  output <- localSystem2("Rscript", c("output.R", "--comp=single", "--output=reportingLCOE", "--outputdirs=output/testOneRegi",
                                      "--slurmConfig='--qos=priority --mem=8000 --wait --time=120'"))
  printIfFailed(output)
  expectSuccessStatus(output)
  remind_reporting_LCOE_file <- "../../output/testOneRegi/REMIND_LCOE_testOneRegi.csv"
  expect_true(file.exists(remind_reporting_LCOE_file))
})

test_that("output.R -> export -> xlsx_IIASA works", {
  exportfiles <- Sys.glob(file.path("..", "..", "output", "export", "*TESTTHAT*"))
  unlink(exportfiles)
  output <- localSystem2("Rscript", c("output.R", "--project=TESTTHAT", "--filename_prefix=TESTTHAT",
                                      "--comp=export", "--output=xlsx_IIASA", "--outputdirs=output/testOneRegi", "--slurmConfig=direct"))
  printIfFailed(output)
  exportfiles <- Sys.glob(file.path("..", "..", "output", "export", "*TESTTHAT*"))
  expect_true(sum(grepl("REMIND_TESTTHAT.*xlsx$", exportfiles)) == 1)
  expect_true(sum(grepl("REMIND_TESTTHAT.*log$", exportfiles)) == 1)
  expect_true(sum(grepl("REMIND_TESTTHAT.*checkSummations\\.csv$", exportfiles)) == 1)
  expect_true(sum(grepl("REMIND_TESTTHAT.*checkSummations.*pdf$", exportfiles)) == 1)
  expectSuccessStatus(output)
})

test_that("cleanup output.R", {
  skipIfPreviousFailed()
  exportfiles <- Sys.glob(file.path("..", "..", "output", "export", "*TESTTHAT*"))
  expect_true(length(exportfiles) > 1)
  unlink(exportfiles)
})

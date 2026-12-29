# |  (C) 2006-2026 Potsdam Institute for Climate Impact Research (PIK)
# |  authors, and contributors see CITATION.cff file. This file is part
# |  of REMIND and licensed under AGPL-3.0-or-later. Under Section 7 of
# |  AGPL-3.0, you are granted additional permissions described in the
# |  REMIND License Exception, version 1.0 (see LICENSE file).
# |  Contact: remind@pik-potsdam.de

skipIfPreviousFailed()

test_that("IEA trade data covers all periods in tHistIEA", {
  gdx <- "../../output/testOneRegi/fulldata.gdx"
  expect_true(file.exists(gdx))

  readRecords <- function(name) gdx2::readGDX(gdx, name, format = "raw")[[1]]$records
  periods <- as.character(readRecords("tHistIEA")[[1]])
  fuels <- as.character(readRecords("peFos")[[1]])
  expect_gt(length(periods), 0)
  expect_gt(length(fuels), 0)

  trade <- readRecords("pm_IO_trade")
  names(trade) <- c("period", "region", "fuel", "flow", "value")
  # GAMS silently treats missing data as zero trade
  trade <- trade[trade$value != 0, ]
  missing <- setdiff(outer(periods, fuels, paste), paste(trade$period, trade$fuel))
  expect_true(length(missing) == 0, info = paste("No IEA trade data for:", paste(missing, collapse = ", ")))
})

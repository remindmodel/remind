# |  (C) 2006-2026 Potsdam Institute for Climate Impact Research (PIK)
# |  authors, and contributors see CITATION.cff file. This file is part
# |  of REMIND and licensed under AGPL-3.0-or-later. Under Section 7 of
# |  AGPL-3.0, you are granted additional permissions described in the
# |  REMIND License Exception, version 1.0 (see LICENSE file).
# |  Contact: remind@pik-potsdam.de

skipIfPreviousFailed()

gdx <- "../../output/testOneRegi/fulldata.gdx"

readRecords <- function(name, columns) {
  records <- gdx2::readGDX(gdx, name, format = "raw")[[1]]$records
  if (is.null(records) || nrow(records) == 0) {
    return(as.data.frame(setNames(rep(list(character(0)), length(columns)), columns)))
  }
  result <- as.data.frame(lapply(records[seq_along(columns)], as.character))
  names(result) <- columns
  if ("value" %in% names(records)) {
    result$value <- records$value
  }
  return(result)
}

process <- function(x) paste(x$tePrc, x$opmoPrc, sep = ".")

test_that("the inputs of the historic steel production fit the process structure", {
  expect_true(file.exists(gdx))

  routes <- readRecords("routeProdData37", "route")$route
  mapping <- readRecords("routeProd2tePrc37", c("route", "tePrc", "opmoPrc"))
  shares <- readRecords("p37_teMatShareHist", c("mat", "tePrc", "opmoPrc"))
  matIn <- readRecords("tePrc2matIn", c("tePrc", "opmoPrc", "mat"))
  matOut <- readRecords("tePrc2matOut", c("tePrc", "opmoPrc", "mat"))
  matFin <- readRecords("matFin", "mat")$mat

  # each route maps onto exactly one process, which makes a final product
  expect_equal(vapply(routes, function(r) sum(mapping$route == r), integer(1)),
               setNames(rep(1L, length(routes)), routes))
  expect_equal(setdiff(process(mapping), process(matOut[matOut$mat %in% matFin, ])), character(0))

  # shares are non-negative and only for producers of the material
  expect_equal(paste(process(shares), shares$mat)[shares$value < 0], character(0))
  expect_equal(setdiff(paste(process(shares), shares$mat), paste(process(matOut), matOut$mat)), character(0))

  # shares are only for materials some process uses
  expect_equal(setdiff(unique(shares$mat[shares$value != 0]), matIn$mat), character(0))

  # shares add up to one for each intermediate material a historic process uses
  historic <- union(process(mapping), process(shares[shares$value != 0, ]))
  used <- unique(matIn$mat[process(matIn) %in% historic & matIn$mat %in% matOut$mat])
  expect_equal(vapply(used, function(m) sum(shares$value[shares$mat == m]), numeric(1)),
               setNames(rep(1, length(used)), used))
})

test_that("the historic steel production follows from the production data", {
  startyear <- gdx2::readGDX(gdx, "cm_startyear", format = "raw")[[1]]$records$value
  skip_if(startyear != 2005, "historic production is only prescribed for cm_startyear 2005")

  mapping <- readRecords("routeProd2tePrc37", c("route", "tePrc", "opmoPrc"))
  shares <- readRecords("p37_teMatShareHist", c("mat", "tePrc", "opmoPrc"))
  shares <- shares[shares$value != 0, ]
  matIn <- readRecords("tePrc2matIn", c("tePrc", "opmoPrc", "mat"))
  routeProd <- readRecords("p37_steelProductionByRoute", c("ttot", "regi", "route"))
  outflow <- readRecords("pm_outflowPrcHist", c("ttot", "regi", "tePrc", "opmoPrc"))
  specMatDem <- readRecords("p37_specMatDem", c("mat", "tePrc", "opmoPrc"))

  years <- unique(outflow$ttot)
  yearRegi <- as.vector(outer(years, readRecords("regi", "regi")$regi, paste, sep = "."))
  valueOf <- function(df, keys) {
    if (nrow(df) == 0) {
      return(rep(0, length(keys)))
    }
    v <- df$value[match(keys, do.call(paste, c(df[setdiff(names(df), "value")], sep = ".")))]
    ifelse(is.na(v), 0, v)
  }
  matDem <- function(yr, m) {
    users <- process(matIn[matIn$mat == m, ])
    sum(valueOf(specMatDem, paste(m, users, sep = ".")) * valueOf(outflow, paste(yr, users, sep = ".")))
  }

  # there is historic production
  expect_gt(length(years), 0)

  # the processes making the final products produce what the data gives for their route
  for (i in seq_len(nrow(mapping))) {
    expect_equal(valueOf(outflow, paste(yearRegi, process(mapping)[i], sep = ".", recycle0 = TRUE)),
                 valueOf(routeProd, paste(yearRegi, mapping$route[i], sep = ".", recycle0 = TRUE)),
                 tolerance = 1e-6, label = process(mapping)[i])
  }

  # the producers of each intermediate material produce their share of what its users need
  for (p in unique(process(shares))) {
    own <- shares[process(shares) == p, ]
    expected <- vapply(yearRegi, function(yr) sum(own$value * vapply(own$mat, matDem, numeric(1), yr = yr)),
                       numeric(1))
    expect_equal(valueOf(outflow, paste(yearRegi, p, sep = ".", recycle0 = TRUE)), unname(expected),
                 tolerance = 1e-6, label = p)
  }
})

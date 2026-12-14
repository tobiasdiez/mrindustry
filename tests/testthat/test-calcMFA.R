# write the steel export of remind-mfa: the routes for `historicYears` only, the rest for `years`
writeSteelRoutes <- function(mfa, scenario = "SSP2", total = 6e9, secondary = 2e9, bof = 3e9, eafDri = 1e9,
                             eafScrap = 2e9, maxScrapShare = 0.5, years = 2000, historicYears = years) {
  writeSteel(mfa, scenario, total, variable = "steel_production_total", years = years)
  writeSteel(mfa, scenario, secondary, variable = "steel_production_secondary", years = years)
  writeSteel(mfa, scenario, bof, variable = "steel_production_bof", years = historicYears)
  writeSteel(mfa, scenario, eafDri, variable = "steel_production_eaf_dri", years = historicYears)
  writeSteel(mfa, scenario, eafScrap, variable = "steel_production_eaf_scrap", years = historicYears)
  writeSteel(mfa, scenario, maxScrapShare, variable = "steel_max_scrap_share", years = years)
}

test_that("calcMFA splits total steel production into primary and secondary production in Gt", {
  mfa <- withr::local_tempdir()
  writeSteelRoutes(mfa)

  x <- calcMFAFrom("steel_production", mfa)

  expect_setequal(magclass::getItems(x, dim = "pf"), c("ue_steel_primary", "ue_steel_secondary"))
  expect_true(all(x[, , "SSP2.ue_steel_primary"] == 4))
  expect_true(all(x[, , "SSP2.ue_steel_secondary"] == 2))
})

test_that("calcMFA weights the maximum secondary steel share by total production", {
  mfa <- withr::local_tempdir()
  writeSteelRoutes(mfa)

  x <- calcMFAFrom("steel_secondary_max_share", mfa, supplementary = TRUE)

  expect_equal(x$unit, "fraction")
  expect_true(all(x$x[, , "SSP2"] == 0.5))
  expect_true(all(x$weight[, , "SSP2"] == 6e9))
})

test_that("calcMFA returns the steel production by route in Gt from 2005 on", {
  mfa <- withr::local_tempdir()
  writeSteelRoutes(mfa, historicYears = c(2000, 2005, 2006))

  x <- calcMFAFrom("steel_production_by_route", mfa)

  expect_equal(magclass::getYears(x, as.integer = TRUE), c(2005, 2006))
  expect_setequal(magclass::getItems(x, dim = "route"), c("bof", "eaf_dri", "eaf_scrap"))
  expect_true(all(x[, , "SSP2.bof"] == 3))
  expect_true(all(x[, , "SSP2.eaf_dri"] == 1))
  expect_true(all(x[, , "SSP2.eaf_scrap"] == 2))
})

test_that("calcMFA's routes add up to primary and secondary steel production in the historic years", {
  mfa <- withr::local_tempdir()
  writeSteelRoutes(mfa, years = c(2005, 2010, 2015), historicYears = c(2005, 2010))

  production <- calcMFAFrom("steel_production", mfa)
  routes <- calcMFAFrom("steel_production_by_route", mfa)

  historic <- magclass::getYears(routes)
  expect_equal(as.vector(production[, historic, "SSP2.ue_steel_primary"]),
               as.vector(routes[, , "SSP2.bof"]) + as.vector(routes[, , "SSP2.eaf_dri"]))
  expect_equal(as.vector(production[, historic, "SSP2.ue_steel_secondary"]),
               as.vector(routes[, , "SSP2.eaf_scrap"]))
})

test_that("calcMFA stops if the maximum secondary steel share and production have different years", {
  mfa <- withr::local_tempdir()
  writeSteelRoutes(mfa)
  writeSteel(mfa, "SSP2", 0.5, variable = "steel_max_scrap_share", years = c(2000, 2005))

  expect_error(calcMFAFrom("steel_secondary_max_share", mfa), "different years")
})

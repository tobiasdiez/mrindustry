#' Calculate REMIND inputs from remind-mfa output
#'
#' Turns the material flows of remind-mfa (see [readMFA()]) into the quantities
#' REMIND uses.
#'
#' @md
#' @param subtype One of
#'   - `steel_production`: crude steel production (Gt/yr) with
#'     - `ue_steel_secondary`: steel made from scrap
#'     - `ue_steel_primary`: the rest of the crude steel production
#'   - `steel_secondary_max_share`: upper limit of the share of
#'     `ue_steel_secondary` in total steel production
#'   - `steel_production_by_route`: crude steel production by route (Gt/yr) in
#'     the historic years with
#'     - `bof`: steel from basic oxygen furnaces
#'     - `eaf_dri`: steel from electric arc furnaces charged with direct
#'       reduced iron
#'     - `eaf_scrap`: steel from electric arc furnaces charged with scrap
#' @param scenarios Scenarios to return, or `NULL` (default) for all scenarios.
#'
#' @author Tobias Diez
#'
#' @seealso [readMFA()], [calcOutput()]
#' @export
calcMFA <- function(subtype, scenarios = NULL) {
  # first year of REMIND (from which on it uses the historic production for calibration)
  remindStartYear <- 2005

  readVariable <- function(variable) {
    x <- collapseDim(readSource("MFA", subtype = variable), dim = "variable")
    if (!is.null(scenarios)) {
      x <- x[, , mrdrivers::toolReplaceShortcuts(scenarios)]
    }
    return(x)
  }

  steelProduction <- function() {
    # convert from t/yr to Gt/yr
    total <- readVariable("steel_production_total") * 1e-9
    secondary <- readVariable("steel_production_secondary") * 1e-9
    x <- mbind(
      add_dimension(total - secondary, dim = 3.2, add = "pf", nm = "ue_steel_primary"),
      add_dimension(secondary, dim = 3.2, add = "pf", nm = "ue_steel_secondary")
    )
    list(x = x,
         weight = NULL,
         unit = "Gt steel/yr",
         description = "Primary and secondary crude steel production")
  }

  steelSecondaryMaxShare <- function() {
    # TODO: Currently, remind-mfa limits the scrap in the metallic input of steel production:
    # scrap input <= steel_max_scrap_share * metallic input.
    # In REMIND, we currently need the upper limit of the share of ue_steel_secondary in production.
    # This currently works since remind-mfa makes ue_steel_secondary from scrap only and
    # ue_steel_primary from iron ore only, but once this changes (e.g. scrap in basic oxygen
    # furnaces) we need to rethink the mapping here.
    share <- readVariable("steel_max_scrap_share")
    production <- readVariable("steel_production_total")
    if (!identical(getYears(share), getYears(production))) {
      stop("remind-mfa exports steel_max_scrap_share and steel production for different years")
    }
    list(x = share,
         weight = production,
         unit = "fraction",
         description = "Maximum share of secondary steel in total steel production")
  }

  steelProductionByRoute <- function() {
    routes <- c(
      bof = "steel_production_bof",
      eaf_dri = "steel_production_eaf_dri",
      eaf_scrap = "steel_production_eaf_scrap"
    )
    x <- mbind(lapply(names(routes), function(route) {
      # convert from t/yr to Gt/yr
      add_dimension(readVariable(routes[[route]]) * 1e-9, dim = 3.2, add = "route", nm = route)
    }))
    # remind-mfa exports the routes from 1900 on, but REMIND only uses them from its start year,
    # so cut the older data to save space
    years <- getYears(x, as.integer = TRUE)
    x <- x[, years[years >= remindStartYear], ]
    list(x = x,
         weight = NULL,
         unit = "Gt steel/yr",
         description = "Historic crude steel production by route")
  }

  switchboard <- list(
    steel_production = steelProduction,
    steel_secondary_max_share = steelSecondaryMaxShare,
    steel_production_by_route = steelProductionByRoute
  )

  if (!subtype %in% names(switchboard)) {
    stop(paste("Invalid subtype -- supported subtypes are:",
               paste(names(switchboard), collapse = ", ")))
  }
  return(switchboard[[subtype]]())
}

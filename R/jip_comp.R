#' JIP-test Parameter Calculation Core Function
#'
#' This function computes the core JIP-test parameters from LI-6800 induction data,
#' following the standard JIP-test definitions. Both the area below the curve
#' and the complementary area between the curve and Fm are returned. Standard
#' JIP-test parameters derived from Area use the complementary (upper) area.
#'
#' @references
#' Tsimilli-Michael, M. (2020). Revisiting JIP-test: An educative review on
#' concepts, assumptions, approximations, definitions and terminology.
#' *Photosynthetica*, 58(SI), 275-292. \doi{10.32615/ps.2019.150}
#'
#' Strasser, R. J., Tsimilli-Michael, M., and Srivastava, A. (2004). Analysis of
#' the chlorophyll a fluorescence transient. In G. C. Papageorgiou and Govindjee
#' (Eds.), *Chlorophyll a Fluorescence: A Signature of Photosynthesis* (pp.
#' 321-362). Springer. \doi{10.1007/978-1-4020-3218-9_12}
#'
#' Kalaji, H. M., Schansker, G., Ladle, R. J., et al. (2014). Frequently asked
#' questions about in vivo chlorophyll fluorescence: practical issues.
#' *Photosynthesis Research*, 122, 121-158. \doi{10.1007/s11120-014-0024-6}
#'
#' @param sample_data Data frame from read_induction() containing at least columns:
#'   SOURCE, MILLI_SEC, DC, FLUOR
#' @param use_PAM Logical indicating whether to use PAM fluorescence (FLUOR column)
#'   or continuous fluorescence (DC column, default)
#' @param anchor_tolerance Maximum relative difference between a target time and
#'   its closest observation. The default is 0.25 (25%). Targets outside this
#'   tolerance return `NA` with a warning. Use `Inf` to disable the check.
#'
#' @return Wide-format data frame with one row per sample and one column per JIP-test parameter,
#'   including:
#'   - Basic fluorescence values (F20us, F50us, F100us, F300us, FJ, FI, FP, Fo, Fm, Fv)
#'   - Derived parameters (VJ, VI, MO, Sm, Ss, tFm, Area_lower, Area_upper,
#'     ECo_RC, N, RC_ABS, gamma_RC)
#'   - Quantum yields (phi_Po, phi_Eo, phi_Ro)
#'   - Energy fluxes (ABS_RC, TRo_RC, ETo_RC, REo_RC)
#'   - Performance indices (PI_ABS, PI_total)
#'   - Probabilities (Psi_Eo, delta_Ro)
#'
#' @seealso [jip_test()]
#' @export

jip_comp = function(sample_data, use_PAM = FALSE, anchor_tolerance = 0.25) {
  # Validate input columns
  required_cols = c("SOURCE", "MILLI_SEC", "DC", "FLUOR")
  if (!all(required_cols %in% colnames(sample_data))) {
    stop(paste("sample_data must contain columns:", paste(required_cols, collapse = ", ")))
  }

  # Extract source identifier (one sample per call)
  source_name = unique(sample_data$SOURCE)
  if (length(source_name) != 1) {
    warning("sample_data contains multiple SOURCE values - using first one")
    source_name = source_name[1]
  }

  if (!is.logical(use_PAM) || length(use_PAM) != 1 || is.na(use_PAM)) {
    stop("`use_PAM` must be a single logical value (TRUE or FALSE).")
  }

  if (!is.numeric(anchor_tolerance) || length(anchor_tolerance) != 1 ||
      is.na(anchor_tolerance) || anchor_tolerance < 0) {
    stop("`anchor_tolerance` must be a single non-negative numeric value.")
  }

  Ft = if (use_PAM) sample_data$FLUOR else sample_data$DC
  time_ms = sample_data$MILLI_SEC
  valid = is.finite(time_ms) & is.finite(Ft)
  if (any(!valid)) {
    warning("Removing ", sum(!valid), " rows with non-finite time or signal values in ", source_name)
  }
  time_ms = time_ms[valid]
  Ft = Ft[valid]
  if (length(time_ms) < 2) {
    stop("At least two finite observations are required in ", source_name)
  }
  if (any(time_ms < 0)) {
    stop("`MILLI_SEC` must not contain negative times in ", source_name)
  }

  order_idx = order(time_ms)
  time_ms_sorted = time_ms[order_idx]
  Ft_sorted = Ft[order_idx]

  get_closest_idx = function(target_ms, label) {
    idx = which.min(abs(time_ms_sorted - target_ms))
    difference = abs(time_ms_sorted[idx] - target_ms)
    if (difference > target_ms * anchor_tolerance) {
      warning(label, " target ", target_ms, " ms is not sampled within the relative tolerance in ",
              source_name, "; closest time is ", time_ms_sorted[idx], " ms.")
      return(NA_integer_)
    }
    idx
  }

  # --------------------------
  # Step 1: Extract key time points (convert us to ms for consistency)
  # --------------------------
  F20us = Ft_sorted[get_closest_idx(0.02, "F20us")]
  F50us = Ft_sorted[get_closest_idx(0.05, "F50us")]
  F100us = Ft_sorted[get_closest_idx(0.1, "F100us")]
  F300us = Ft_sorted[get_closest_idx(0.3, "F300us")]
  FJ = Ft_sorted[get_closest_idx(2, "FJ")]
  FI = Ft_sorted[get_closest_idx(30, "FI")]
  FP = max(Ft_sorted)                        # Maximum fluorescence (Fm)
  tFm = time_ms_sorted[which.max(Ft_sorted)] # Time of maximum fluorescence (ms)

  # --------------------------
  # Step 2: Basic parameters and areas on the linear time scale
  # --------------------------
  Fo = F20us                          # Minimum fluorescence (20us)
  Fm = FP                             # Maximum fluorescence
  Fv = Fm - Fo                        # Variable fluorescence
  if (!is.na(Fv) && Fv < 0) warning(paste("Negative Fv detected in", source_name, "- check data quality"))

  areas = calculate_ojip_areas(time_ms_sorted, Ft_sorted, Fo, Fm, tFm)
  Area_lower = unname(areas["Area_lower"])
  Area_upper = unname(areas["Area_upper"])
  if (is.na(Area_lower)) {
    warning(paste("Insufficient data points for area calculation in", source_name))
  }

  # --------------------------
  # Step 3: Normalized parameters
  # --------------------------
  VJ = if (!is.na(Fv) && Fv != 0) (FJ - Fo) / Fv else NA  # J-step normalized fluorescence (V_J)
  VI = if (!is.na(Fv) && Fv != 0) (FI - Fo) / Fv else NA  # I-step normalized fluorescence (V_I)

  # --------------------------
  # Step 4: Kinetic parameters
  # --------------------------
  MO = if (!is.na(Fv) && Fv != 0) 4 * (F300us - F50us) / Fv else NA  # Initial slope (M_O)
  Sm = if (!is.na(Fv) && Fv != 0) Area_upper / Fv else NA            # Normalized complementary area (S_m)
  Ss = if (!is.na(MO) && MO != 0) VJ / MO else NA      # O-J phase normalized area (S_s)

  # --------------------------
  # Step 5: Quantum yields & efficiencies
  # --------------------------
  phi_Po = if (!is.na(Fm) && Fm != 0 && !is.na(Fo)) 1 - (Fo / Fm) else NA          # Maximum quantum yield (phi_Po)
  phi_Eo = if (!is.na(phi_Po) && !is.na(VJ)) phi_Po * (1 - VJ) else NA  # Electron transport yield (phi_Eo)
  phi_Ro = if (!is.na(phi_Po) && !is.na(VI)) phi_Po * (1 - VI) else NA  # Reduction yield (phi_Ro)

  Psi_Eo = if (!is.na(VJ)) 1 - VJ else NA              # Electron transport probability (psi_Eo)
  delta_Ro = if (!is.na(VJ) && !is.na(VI) && (1 - VJ) != 0) (1 - VI) / (1 - VJ) else NA  # End electron transport probability (delta_Ro)

  # --------------------------
  # Step 6: Energy fluxes per reaction center (RC)
  # --------------------------
  ABS_RC = if (!is.na(MO) && !is.na(VJ) && !is.na(phi_Po) && VJ != 0 && phi_Po != 0) {
    MO * (1 / VJ) * (1 / phi_Po)
  } else {
    NA
  }  # Absorption flux (ABS/RC)

  TRo_RC = if (!is.na(MO) && !is.na(VJ) && VJ != 0) MO * (1 / VJ) else NA  # Trapped energy flux (TR_o/RC)
  ETo_RC = if (!is.na(TRo_RC) && !is.na(Psi_Eo)) TRo_RC * Psi_Eo else NA  # Electron transport flux (ET_o/RC)
  REo_RC = if (!is.na(ETo_RC) && !is.na(delta_Ro)) ETo_RC * delta_Ro else NA  # Reduction flux (RE_o/RC)

  # --------------------------
  # Step 7: Additional biophysical parameters
  # --------------------------
  ECo_RC = Sm                                           # Electron transport chain capacity (ECo/RC)
  N = if (!is.na(Sm) && !is.na(MO) && !is.na(VJ) && VJ != 0) Sm * (MO / VJ) else NA  # Turnover number (N)
  RC_ABS = if (!is.na(ABS_RC) && ABS_RC != 0) 1 / ABS_RC else NA  # RC/ABS ratio (reaction centers per absorption)
  gamma_RC = if (!is.na(RC_ABS)) RC_ABS / (RC_ABS + 1) else NA  # RC concentration ratio (gamma_RC)

  # --------------------------
  # Step 8: Performance indices
  # --------------------------
  PI_ABS = if (!is.na(gamma_RC) && !is.na(phi_Po) && !is.na(Psi_Eo) &&
               (1 - gamma_RC) != 0 && (1 - phi_Po) != 0 && (1 - Psi_Eo) != 0) {
    (gamma_RC / (1 - gamma_RC)) * (phi_Po / (1 - phi_Po)) * (Psi_Eo / (1 - Psi_Eo))
  } else {
    NA
  }  # Performance index (PI_ABS)

  PI_total = if (!is.na(PI_ABS) && !is.na(delta_Ro) && (1 - delta_Ro) != 0) {
    PI_ABS * (delta_Ro / (1 - delta_Ro))
  } else {
    NA
  }  # Extended performance index (PI_total)

  # --------------------------
  # Step 9: Organize output (WIDE FORMAT - 1 row per sample, 1 column per parameter)
  # --------------------------
  data.frame(
    SOURCE = source_name,
    # Basic fluorescence
    F20us = round(F20us, 6),
    F50us = round(F50us, 6),
    F100us = round(F100us, 6),
    F300us = round(F300us, 6),
    FJ = round(FJ, 6),
    FI = round(FI, 6),
    FP = round(FP, 6),
    # Derived basic parameters
    Fo = round(Fo, 6),
    Fm = round(Fm, 6),
    Fv = round(Fv, 6),
    tFm = round(tFm, 6),
    Area_lower = round(Area_lower, 6),
    Area_upper = round(Area_upper, 6),
    # Normalized parameters
    VJ = round(VJ, 6),
    VI = round(VI, 6),
    # Kinetic parameters
    MO = round(MO, 6),
    Sm = round(Sm, 6),
    Ss = round(Ss, 6),
    # Quantum yields
    phi_Po = round(phi_Po, 6),
    phi_Eo = round(phi_Eo, 6),
    phi_Ro = round(phi_Ro, 6),
    # Probabilities
    Psi_Eo = round(Psi_Eo, 6),
    delta_Ro = round(delta_Ro, 6),
    # Energy fluxes
    ABS_RC = round(ABS_RC, 6),
    TRo_RC = round(TRo_RC, 6),
    ETo_RC = round(ETo_RC, 6),
    REo_RC = round(REo_RC, 6),
    # Additional parameters
    ECo_RC = round(ECo_RC, 6),
    N = round(N, 6),
    RC_ABS = round(RC_ABS, 6),
    gamma_RC = round(gamma_RC, 6),
    # Performance indices
    PI_ABS = round(PI_ABS, 6),
    PI_total = round(PI_total, 6),
    stringsAsFactors = FALSE
  )
}

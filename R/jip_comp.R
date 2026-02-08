#' JIP-test Parameter Calculation Core Function
#'
#' This internal function computes the core JIP-test parameters from LI-6800 induction data,
#' following the methodology described in:
#' Tsimilli-Michael M. Revisiting JIP-test: An educative review on concepts, assumptions,
#' approximations, definitions and terminology[J]. Photosynthetica, 2019, 57(SI): 90-107.
#'
#' @param sample_data Data frame from read_induction() containing at least columns:
#'   SOURCE, MILLI_SEC, DC, FLUOR
#' @param use_PAM Logical indicating whether to use PAM fluorescence (FLUOR column) 
#'   or continuous fluorescence (DC column, default)
#'
#' @return Wide-format data frame with one row per sample and one column per JIP-test parameter,
#'   including:
#'   - Basic fluorescence values (F20us, F50us, F100us, F300us, FJ, FI, FP, Fo, Fm, Fv)
#'   - Derived parameters (VJ, VI, MO, Sm, Ss, tFm, Area, ECo_RC, N, RC_ABS, gamma_RC)
#'   - Quantum yields (phi_Po, phi_Eo, phi_Ro)
#'   - Energy fluxes (ABS_RC, TRo_RC, ETo_RC, REo_RC)
#'   - Performance indices (PI_ABS, PI_total)
#'   - Probabilities (Psi_Eo, delta_Ro)
#'
#' @keywords internal
#' @export
#' @importFrom stats complete.cases


jip_comp <- function(sample_data, use_PAM = FALSE) {
  # Validate input columns
  required_cols <- c("SOURCE", "MILLI_SEC", "DC", "FLUOR")
  if (!all(required_cols %in% colnames(sample_data))) {
    stop(paste("sample_data must contain columns:", paste(required_cols, collapse = ", ")))
  }
  
  # Extract source identifier (one sample per call)
  source_name <- unique(sample_data$SOURCE)
  if (length(source_name) != 1) {
    warning("sample_data contains multiple SOURCE values - using first one")
    source_name <- source_name[1]
  }
  
  # Select fluorescence signal and time data
  if (use_PAM) {
    Ft <- sample_data$FLUOR
  } else {
    Ft <- sample_data$DC
  }
  time_ms <- sample_data$MILLI_SEC
  
  # Sort data by time to ensure chronological order
  order_idx <- order(time_ms)
  time_ms_sorted <- time_ms[order_idx]
  Ft_sorted <- Ft[order_idx]
  
  # Helper function to find closest time index (ms)
  get_closest_idx <- function(target_ms) {
    which.min(abs(time_ms_sorted - target_ms))
  }
  
  # --------------------------
  # Step 1: Extract key time points (convert us to ms for consistency)
  # --------------------------
  F20us <- Ft_sorted[get_closest_idx(0.02)]   # 20 microseconds = 0.02 ms
  F50us <- Ft_sorted[get_closest_idx(0.05)]   # 50 microseconds = 0.05 ms
  F100us <- Ft_sorted[get_closest_idx(0.1)]   # 100 microseconds = 0.1 ms
  F300us <- Ft_sorted[get_closest_idx(0.3)]   # 300 microseconds = 0.3 ms
  FJ <- Ft_sorted[get_closest_idx(2)]         # J-step (2 ms)
  FI <- Ft_sorted[get_closest_idx(30)]        # I-step (30 ms)
  FP <- max(Ft_sorted)                        # Maximum fluorescence (Fm)
  tFm <- time_ms_sorted[which.max(Ft_sorted)] # Time of maximum fluorescence (ms)
  
  # Calculate area under OJIP curve (trapezoidal rule, from 0 to tFm)
  curve_range <- which(time_ms_sorted <= tFm)
  if (length(curve_range) >= 2) {
    time_segment <- time_ms_sorted[curve_range]
    signal_segment <- Ft_sorted[curve_range]
    Area <- sum(diff(time_segment) * (signal_segment[-1] + signal_segment[-length(signal_segment)]) / 2)
  } else {
    Area <- NA
    warning(paste("Insufficient data points for area calculation in", source_name))
  }
  
  # --------------------------
  # Step 2: Basic parameters
  # --------------------------
  Fo <- F20us                          # Minimum fluorescence (20us)
  Fm <- FP                             # Maximum fluorescence
  Fv <- Fm - Fo                        # Variable fluorescence
  if (Fv < 0) warning(paste("Negative Fv detected in", source_name, "- check data quality"))
  
  # --------------------------
  # Step 3: Normalized parameters
  # --------------------------
  VJ <- if (Fv != 0) (FJ - Fo) / Fv else NA  # J-step normalized fluorescence (V_J)
  VI <- if (Fv != 0) (FI - Fo) / Fv else NA  # I-step normalized fluorescence (V_I)
  
  # --------------------------
  # Step 4: Kinetic parameters
  # --------------------------
  MO <- if (Fv != 0) 4 * (F300us - F50us) / Fv else NA  # Initial slope (M_O)
  Sm <- if (Fv != 0) Area / Fv else NA                  # Normalized area (S_m)
  Ss <- if (!is.na(MO) && MO != 0) VJ / MO else NA      # O-J phase normalized area (S_s)
  
  # --------------------------
  # Step 5: Quantum yields & efficiencies
  # --------------------------
  phi_Po <- if (Fm != 0) 1 - (Fo / Fm) else NA          # Maximum quantum yield (φ_Po)
  phi_Eo <- if (!is.na(phi_Po) && !is.na(VJ)) phi_Po * (1 - VJ) else NA  # Electron transport yield (φ_Eo)
  phi_Ro <- if (!is.na(phi_Po) && !is.na(VI)) phi_Po * (1 - VI) else NA  # Reduction yield (φ_Ro)
  
  Psi_Eo <- if (!is.na(VJ)) 1 - VJ else NA              # Electron transport probability (ψ_Eo)
  delta_Ro <- if (!is.na(VJ) && !is.na(VI) && (1 - VJ) != 0) (1 - VI) / (1 - VJ) else NA  # End electron transport probability (δ_Ro)
  
  # --------------------------
  # Step 6: Energy fluxes per reaction center (RC)
  # --------------------------
  ABS_RC <- if (!is.na(MO) && !is.na(VJ) && !is.na(phi_Po) && VJ != 0 && phi_Po != 0) {
    MO * (1 / VJ) * (1 / phi_Po)
  } else {
    NA
  }  # Absorption flux (ABS/RC)
  
  TRo_RC <- if (!is.na(MO) && VJ != 0) MO * (1 / VJ) else NA  # Trapped energy flux (TR_o/RC)
  ETo_RC <- if (!is.na(TRo_RC) && !is.na(Psi_Eo)) TRo_RC * Psi_Eo else NA  # Electron transport flux (ET_o/RC)
  REo_RC <- if (!is.na(ETo_RC) && !is.na(delta_Ro)) ETo_RC * delta_Ro else NA  # Reduction flux (RE_o/RC)
  
  # --------------------------
  # Step 7: Additional biophysical parameters
  # --------------------------
  ECo_RC <- Sm                                           # Electron transport chain capacity (ECo/RC)
  N <- if (!is.na(Sm) && !is.na(MO) && !is.na(VJ) && VJ != 0) Sm * (MO / VJ) else NA  # Turnover number (N)
  RC_ABS <- if (!is.na(ABS_RC) && ABS_RC != 0) 1 / ABS_RC else NA  # RC/ABS ratio (reaction centers per absorption)
  gamma_RC <- if (!is.na(RC_ABS)) RC_ABS / (RC_ABS + 1) else NA  # RC concentration ratio (γ_RC)
  
  # --------------------------
  # Step 8: Performance indices
  # --------------------------
  PI_ABS <- if (!is.na(gamma_RC) && !is.na(phi_Po) && !is.na(Psi_Eo) &&
               (1 - gamma_RC) != 0 && (1 - phi_Po) != 0 && (1 - Psi_Eo) != 0) {
    (gamma_RC / (1 - gamma_RC)) * (phi_Po / (1 - phi_Po)) * (Psi_Eo / (1 - Psi_Eo))
  } else {
    NA
  }  # Performance index (PI_ABS)
  
  PI_total <- if (!is.na(PI_ABS) && !is.na(delta_Ro) && (1 - delta_Ro) != 0) {
    PI_ABS * (delta_Ro / (1 - delta_Ro))
  } else {
    NA
  }  # Extended performance index (PI_total)
  
  # --------------------------
  # Step 9: Organize output (WIDE FORMAT - 1 row per sample, 1 column per parameter)
  # --------------------------
  output_df <- data.frame(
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
    Area = round(Area, 6),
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
  
  return(output_df)
}

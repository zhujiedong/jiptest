#' Calculate Areas Around the Fluorescence Rise Curve
#'
#' Calculates the area below the fluorescence curve and the complementary area
#' between the curve and its maximum, using trapezoidal integration on the
#' original linear time scale.
#'
#' @param df A data frame containing `MILLI_SEC` (time in milliseconds) and the
#'   selected fluorescence column (`FLUOR` or `DC`).
#' @param use_PAM A logical value. If `TRUE` (default), use `FLUOR`; otherwise,
#'   use `DC`.
#' @param type The area to return: `"lower"` for \eqn{\int F_t\,dt}, or
#'   `"upper"` for \eqn{\int (F_m-F_t)\,dt}.
#'
#' @return A numeric scalar in fluorescence units x milliseconds.
#'
#' @details
#' Integration runs from time zero to the first occurrence of the maximum
#' fluorescence. When the first record is after time zero, the fluorescence at
#' 20 microseconds is held constant back to time zero. The upper area is the
#' standard JIP-test complementary area; the lower area is provided as a
#' separate geometric quantity.
#'
#' @references
#' Tsimilli-Michael, M. (2020). Revisiting JIP-test: An educative review on
#' concepts, assumptions, approximations, definitions and terminology.
#' *Photosynthetica*, 58(SI), 275-292.
#' \doi{10.32615/ps.2019.150}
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
#' @examples
#' df = data.frame(
#'   MILLI_SEC = c(0, 1, 2),
#'   FLUOR = c(100, 200, 300),
#'   DC = c(100, 200, 300)
#' )
#' area_cal(df, type = "lower")
#' area_cal(df, type = "upper")
#'
#' @export

area_cal = function(df, use_PAM = TRUE, type = c("lower", "upper")) {
  if (!is.data.frame(df)) {
    stop("`df` must be a data frame.")
  }
  if (!is.logical(use_PAM) || length(use_PAM) != 1 || is.na(use_PAM)) {
    stop("`use_PAM` must be a single logical value (TRUE or FALSE).")
  }
  type = match.arg(type)

  signal_col = if (use_PAM) "FLUOR" else "DC"
  required_cols = c("MILLI_SEC", signal_col)
  missing_cols = setdiff(required_cols, colnames(df))
  if (length(missing_cols) > 0) {
    stop("The input data frame is missing required columns: ",
         paste(missing_cols, collapse = ", "))
  }

  time_ms = df$MILLI_SEC
  signal = df[[signal_col]]
  valid = is.finite(time_ms) & is.finite(signal)
  if (any(!valid)) {
    warning("Removing ", sum(!valid), " rows with non-finite time or signal values.")
    time_ms = time_ms[valid]
    signal = signal[valid]
  }
  if (length(time_ms) < 2) {
    stop("At least two finite observations are required.")
  }
  if (any(time_ms < 0)) {
    stop("`MILLI_SEC` must not contain negative times.")
  }

  order_idx = order(time_ms)
  time_ms = time_ms[order_idx]
  signal = signal[order_idx]

  peak_index = which.max(signal)
  if (peak_index == 1) {
    warning("The peak of the ", signal_col,
            " signal is at the first data point; the area is not meaningful.")
    return(NA_real_)
  }

  Fo = signal[which.min(abs(time_ms - 0.02))]
  Fm = signal[peak_index]
  areas = calculate_ojip_areas(time_ms, signal, Fo, Fm, time_ms[peak_index])

  unname(areas[[if (type == "lower") "Area_lower" else "Area_upper"]])
}

calculate_ojip_areas = function(time_ms, signal, Fo, Fm, tFm) {
  segment = which(time_ms <= tFm)
  if (length(segment) < 2) {
    return(c(Area_lower = NA_real_, Area_upper = NA_real_))
  }

  time_segment = time_ms[segment]
  signal_segment = signal[segment]
  if (time_segment[1] > 0) {
    time_segment = c(0, time_segment)
    signal_segment = c(Fo, signal_segment)
  }

  Area_lower = sum(
    diff(time_segment) *
      (signal_segment[-1] + signal_segment[-length(signal_segment)]) / 2
  )
  Area_upper = Fm * tFm - Area_lower

  c(Area_lower = Area_lower, Area_upper = Area_upper)
}

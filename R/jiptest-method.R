#' @title Plot JIP test data measured by LI-6800
#'
#' @description Visualizes OJIP curves as relative variable fluorescence
#'   \eqn{V_t=(F_t-F_o)/(F_m-F_o)}, by default on a logarithmic time axis.
#'
#' @param x Data frame: files read by \code{read_induction} or \code{read_all_induction}
#' @param def_pch Numeric/vector: Point character(s) for plotting (default: 19)
#' @param type Character: Plot type passed to \code{points}, such as "p", "l",
#'   "b", or "o" (default: "p")
#' @param alpha Numeric: Transparency degree of colors (0-1, default: 0.6)
#' @param legend_pos Character/numeric: Legend position (default: "topleft").
#'   Can be "topleft", "topright", "bottomleft", "bottomright", "top", "bottom",
#'   "left", "right", "center" or a numeric vector of length 2 (x,y coordinates)
#' @param leg_cex Numeric: Text size of legend (default: 0.6)
#' @param leg_point_cex Numeric: Point size in legend (default: 0.9)
#' @param leg_bty Character: Box type for legend ("n" = no box, "o" = box, default: "n")
#' @param xlim Numeric vector: Limits for the X axis (default: NULL, auto-calculated)
#' @param ylim Numeric vector: Limits for the Y axis (default: NULL, calculated
#'   from the data with a 5% buffer)
#' @param xlab Character: X axis label (default: "Time (ms)")
#' @param ylab Character: Y axis label (default: "Relative variable fluorescence (Vt)")
#' @param col Character/vector: Custom colors for groups (default: NULL, uses palette.colors)
#' @param log Character: Logarithmic axis ("x" for X-axis only, default: "x";
#'   use "" for no log axis)
#' @param xmark Expression/numeric: X tick mark labels (default: scientific notation)
#' @param xat Numeric: Positions for X axis tick marks (default: c(0.001, 0.01, 0.1, 1, 10, 100, 1000))
#' @param use_PAM Logical: Whether to use PAM signal (NORM_FLUOR) instead of DC signal (NORM_DC)
#'   (default: FALSE)
#' @param add_leg Logical: Whether to add legend (default: TRUE)
#' @param add_grid Logical: Whether to add grid lines (default: TRUE)
#' @param add_f0 Logical: Whether to draw a reference line at the mean relative
#'   fluorescence at 20 microseconds (default: FALSE)
#' @param grid_lty Numeric: Grid line type (default: 3, dashed)
#' @param grid_col Character: Grid line color (default: "gray80")
#' @param main Character: Plot title (default: NULL)
#' @param main_cex Numeric: Title size (default: 1.2)
#' @param axis_cex Numeric: Axis text size (default: 0.9)
#' @param labs_cex Numeric: Axis label size (default: 1.0)
#' @param line_width Numeric: Line width for points (default: 0.5)
#' @param show_labels Logical: Whether to show sample labels next to curves (default: FALSE)
#' @param label_cex Numeric: Size of sample labels (default: 0.7)
#' @param label_offset Numeric: Offset for sample labels (default: 0.02)
#' @param ... Additional graphical parameters passed only to \code{points}
#'
#' @importFrom graphics points abline legend text axis grid par
#' @importFrom grDevices palette.colors adjustcolor
#' @importFrom stats na.omit
#' @export
#'
#' @examples
#' \dontrun{
#' # Basic plot
#' plot.jip(x)
#'
#' # With custom colors and title
#' plot.jip(x, col = c("red", "blue", "green"), main = "JIP Test Results")
#'
#' # Use PAM signal, show sample labels, change legend position
#' plot.jip(x, use_PAM = TRUE, show_labels = TRUE, legend_pos = "bottomright")
#'
#' # Custom grid and axis settings
#' plot.jip(x, grid_lty = 1, grid_col = "gray50", axis_cex = 1.0)
#' }

plot.jip = function(x,
                     def_pch = 19,
                     type = "p",
                     alpha = 0.6,
                     leg_bty = "n",
                     leg_cex = 0.6,
                     leg_point_cex = 0.9,
                     legend_pos = "topleft",
                     xlim = NULL,
                     ylim = NULL,
                     xlab = "Time (ms)",
                     ylab = "Relative variable fluorescence (Vt)",
                     col = NULL,
                     log = "x",
                     xmark = c(expression(10^{-3}), expression(10^{-2}), expression(10^{-1}),
                               expression(10^{0}), expression(10^{1}), expression(10^2), expression(10^3)),
                     xat = c(0.001, 0.01, 0.1, 1, 10, 100, 1000),
                     use_PAM = FALSE,
                     add_leg = TRUE,
                     add_grid = TRUE,
                     add_f0 = FALSE,
                     grid_lty = 3,
                     grid_col = "gray80",
                     main = NULL,
                     main_cex = 1.2,
                     axis_cex = 0.9,
                     labs_cex = 1.0,
                     line_width = 0.5,
                     show_labels = FALSE,
                     label_cex = 0.7,
                     label_offset = 0.02,
                     ...) {

  # --------------------------
  # Input Validation
  # --------------------------
  if (!is.data.frame(x)) {
    stop("x must be a data frame from read_induction or read_all_induction")
  }
  if (!is.logical(use_PAM) || length(use_PAM) != 1 || is.na(use_PAM)) {
    stop("`use_PAM` must be a single logical value (TRUE or FALSE).")
  }
  if (!is.character(type) || length(type) != 1 || is.na(type)) {
    stop("`type` must be a single character value accepted by points().")
  }
  if (!is.logical(add_f0) || length(add_f0) != 1 || is.na(add_f0)) {
    stop("`add_f0` must be a single logical value (TRUE or FALSE).")
  }
  
  # Check required columns
  required_cols = c("SOURCE", "MILLI_SEC")
  signal_col = if (use_PAM) "NORM_FLUOR" else "NORM_DC"
  required_cols = c(required_cols, signal_col)
  
  missing_cols = setdiff(required_cols, colnames(x))
  if (length(missing_cols) > 0) {
    stop(paste("Data frame missing required columns:", paste(missing_cols, collapse = ", ")))
  }
  
  # Remove NA values
  x = na.omit(x[, required_cols])
  
  if (nrow(x) == 0) {
    stop("No valid data after removing NA values")
  }

  # --------------------------
  # Prepare Group Information
  # --------------------------
  x$SOURCE = as.factor(x$SOURCE)
  groups = levels(x$SOURCE)
  group_data = split(x, x$SOURCE)
  n_groups = length(groups)
  
  # --------------------------
  # Color Preparation
  # --------------------------
  if (is.null(col)) {
    # Use distinct palette, handle more groups by recycling
    col = palette.colors(n = n_groups, palette = "Set1", alpha = alpha, recycle = TRUE)
  } else {
    # Ensure color vector matches number of groups
    if (length(col) != n_groups) {
      warning(paste("Color vector length (", length(col), ") does not match number of groups (", 
                    n_groups, "). Recycling colors.", sep = ""))
      col = rep(col, length.out = n_groups)
    }
    # Apply alpha if not already applied
    col = adjustcolor(col, alpha.f = alpha)
  }

  # --------------------------
  # Point Character Preparation
  # --------------------------
  if (length(def_pch) != 1 && length(def_pch) != n_groups) {
    warning(paste("pch vector length (", length(def_pch), ") does not match number of groups (", 
                  n_groups, "). Using default pch = 19.", sep = ""))
    def_pch = 19
  }
  pch_vec = if (length(def_pch) == 1) rep(def_pch, n_groups) else def_pch

  # --------------------------
  # Axis Limit Preparation
  # --------------------------
  # X axis limits (ensure log-compatible)
  if (is.null(xlim)) {
    x_min = min(x$MILLI_SEC, na.rm = TRUE)
    x_max = max(x$MILLI_SEC, na.rm = TRUE)
    # Add small buffer for log scale
    xlim = c(x_min * 0.9, x_max * 1.1)
  } else {
    if (any(xlim <= 0) && log == "x") {
      warning("xlim contains non-positive values with log='x'. Adjusting to positive values.")
      xlim[xlim <= 0] = min(x$MILLI_SEC[x$MILLI_SEC > 0], na.rm = TRUE) * 0.9
    }
  }

  # Y axis limits retain negative Vt values caused by noise or poor curves
  if (is.null(ylim)) {
    y_range = range(x[[signal_col]], na.rm = TRUE)
    y_pad = diff(y_range) * 0.05
    if (y_pad == 0) y_pad = 0.05
    ylim = y_range + c(-y_pad, y_pad)
  }

  # --------------------------
  # Plot Setup
  # --------------------------
  # Save original par settings
  old_par = par(no.readonly = TRUE)
  on.exit(par(old_par))  # Restore par settings on exit

  # Set plot margins and text sizes
  par(
    mar = c(4.5, 4.5, 3, 1.5) + 0.1,  # Adjust margins for better labels
    cex.main = main_cex,
    cex.axis = axis_cex,
    cex.lab = labs_cex
  )

  # --------------------------
  # Create Base Plot
  # --------------------------
  plot(
    x = x$MILLI_SEC,
    y = x[[signal_col]],
    log = log,
    xlim = xlim,
    ylim = ylim,
    xlab = xlab,
    ylab = ylab,
    col = col[x$SOURCE],
    pch = pch_vec[x$SOURCE],
    lwd = line_width,
    xaxt = "n",
    main = main,
    type = "n"  # Initialize empty plot first for better control
  )

  # Add grid (improved visibility)
  if (add_grid) {
    grid(
      nx = NA,  # Auto x grid
      ny = NULL,  # Manual y grid for better spacing
      lty = grid_lty,
      col = grid_col,
      lwd = 0.8
    )
    # Add vertical grid lines at xat positions
    abline(v = xat, lty = grid_lty, col = grid_col, lwd = 0.8)
  }

  # Add data points (plot group by group for better control)
  for (i in seq_along(groups)) {
    curve_data = group_data[[i]]
    run_id = cumsum(c(TRUE, diff(curve_data$MILLI_SEC) < 0))
    curve_runs = split(curve_data, run_id)
    for (run_data in curve_runs) {
      points(
        x = run_data$MILLI_SEC,
        y = run_data[[signal_col]],
        col = col[i],
        pch = pch_vec[i],
        lwd = line_width,
        type = type,
        ...
      )
    }
  }

  # --------------------------
  # Custom X Axis
  # --------------------------
  axis(
    side = 1,
    at = xat,
    labels = xmark,
    las = 1,  # Horizontal axis labels
    tcl = -0.5  # Tick length
  )

  # --------------------------
  # Add Legend
  # --------------------------
  if (add_leg && n_groups > 0) {
    # Handle custom legend positions
    if (is.character(legend_pos)) {
      legend_pos = match.arg(
        legend_pos,
        choices = c("topleft", "topright", "bottomleft", "bottomright",
                   "top", "bottom", "left", "right", "center")
      )
    }

    legend(
      x = legend_pos,
      legend = groups,
      col = col,
      pch = if (type %in% c("p", "b", "o")) pch_vec else NULL,
      lty = if (type %in% c("l", "b", "o")) 1 else 0,
      lwd = line_width,
      cex = leg_cex,
      pt.cex = leg_point_cex,
      pt.lwd = line_width,
      bty = leg_bty,
      bg = if (leg_bty == "o") adjustcolor("white", alpha.f = 0.8) else NA,
      box.lwd = if (leg_bty == "o") 1 else 0,
      inset = 0.02  # Small inset to prevent legend from being cut off
    )
  }

  # --------------------------
  # Add Sample Labels (Optional)
  # --------------------------
  if (show_labels) {
    for (i in seq_along(groups)) {
      curve_data = group_data[[i]]
      # Place label at the last data point (or maximum time point)
      label_point = curve_data[which.max(curve_data$MILLI_SEC), ]
      text(
        x = label_point$MILLI_SEC,
        y = label_point[[signal_col]] + label_offset,
        labels = groups[i],
        cex = label_cex,
        col = col[i],
        adj = 0  # Left-align text
      )
    }
  }

  # --------------------------
  # Add Reference Lines (Optional)
  # --------------------------
  if (add_f0) {
    f0_values = vapply(group_data, function(curve_data) {
      curve_data[[signal_col]][which.min(abs(curve_data$MILLI_SEC - 0.02))]
    }, numeric(1))
    abline(h = mean(f0_values), col = adjustcolor("gray50", alpha.f = 0.5), lty = 2, lwd = 0.8)
    text(x = max(xlim), y = mean(f0_values), labels = "F0",
         col = adjustcolor("gray50", alpha.f = 0.7), cex = 0.7, adj = 1)
  }

  invisible(x)  # Return data frame invisibly for chaining
}


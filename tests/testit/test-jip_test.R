# Integration tests: batch read -> jip_test -> jip_pca -> plot

test_dir = system.file("extdata", "test", package = "jiptest")
n_files = length(list.files(test_dir, pattern = "\\.xlsx$"))

if (n_files == 0) {

  message("no bundled .xlsx test data found; skipping jip_test integration tests")

} else {

  all = read_all_induction(test_dir, verbose = FALSE)

  # --- jip_test ---
  res = jip_test(all)
  assert(is.data.frame(res))
  # one row per SOURCE
  assert(nrow(res) %==% length(unique(all$SOURCE)))
  # key columns present
  assert(all(c("SOURCE", "Fo", "Fm", "Fv", "phi_Po", "PI_ABS", "PI_total",
               "VJ", "VI", "MO", "Sm", "Area_lower", "Area_upper") %in% colnames(res)))
  # biologically sane ranges
  assert(all(res$phi_Po > 0 & res$phi_Po < 1))
  assert(all(res$Fm > res$Fo))
  assert(all(res$PI_ABS > 0, na.rm = TRUE))
  assert(all(res$Area_lower >= 0 & res$Area_upper >= 0))
  assert(all(abs(res$Area_lower + res$Area_upper - res$Fm * res$tFm) < 1e-5))
  assert(all(abs(res$Sm - res$Area_upper / res$Fv) < 1e-5))

  # DC vs PAM give different results
  res_pam = jip_test(all, use_PAM = TRUE)
  assert(nrow(res_pam) %==% nrow(res))
  assert(!isTRUE(all.equal(res$Fv, res_pam$Fv)))

  # verbose mode runs without error (messages are fine)
  assert(!has_error(suppressMessages(jip_test(all, verbose = TRUE))))

  # invalid input -> informative errors
  assert(has_error(jip_test("not a data frame")))                       # wrong type
  assert(has_error(jip_test(data.frame(x = 1)), "SOURCE"))             # missing SOURCE column

  # --- jip_pca ---
  if (nrow(res) >= 2) {
    pc = jip_pca(res)
    assert(is.data.frame(pc))
    assert(nrow(pc) %==% nrow(res))
    assert(pc$SOURCE %==% res$SOURCE)              # SOURCE column preserved, first
    # no NA / Inf left in numeric part
    num = pc[, -1]
    assert(all(complete.cases(num)))
    assert(all(vapply(num, function(x) all(is.finite(x)), logical(1))))
  } else {
    message("fewer than 2 samples; skipping jip_pca checks")
  }

  # --- plot.jip ---
  td = tempfile(fileext = ".png")
  png(td, width = 480, height = 360)
  p1 = plot(all, use_PAM = FALSE)
  p2 = plot(all, use_PAM = TRUE, show_labels = TRUE, legend_pos = "bottomright")
  plot(all, cex = 1.2)
  plot(all, type = "l")
  plot(all, type = "o", add_f0 = TRUE)
  dev.off()
  unlink(td)
  # plot returns the (cleaned) data frame invisibly
  assert(inherits(p1, "data.frame"))

  # plot on a 2-sample subset with custom colors
  two = unique(all$SOURCE)[1:2]
  sub = all[all$SOURCE %in% two, ]
  td2 = tempfile(fileext = ".png")
  png(td2, width = 480, height = 360)
  plot(sub, col = c("red", "blue"), main = "test")
  dev.off()
  unlink(td2)

  # plot guards: missing columns -> error (need the jip class to dispatch)
  bad = structure(data.frame(a = 1), class = c("jip", "data.frame"))
  assert(has_error(plot(bad)))
}

# Tests for read_induction() / read_all_induction() using the bundled LI-6800 files

test_dir = system.file("extdata", "test", package = "jiptest")
xlsx_files = list.files(test_dir, pattern = "\\.xlsx$", full.names = TRUE)

if (length(xlsx_files) == 0) {

  message("no bundled .xlsx test data found; skipping read_induction tests")

} else {

  f = xlsx_files[1]
  d = read_induction(f)

  # class and structure
  assert(inherits(d, "jip"))
  assert(is.data.frame(d))
  assert(all(c("SOURCE", "SECS", "MILLI_SEC", "FLUOR", "DC",
               "NORM_FLUOR", "NORM_DC") %in% colnames(d)))

  # SOURCE is the file name without extension
  assert(d$SOURCE[1] %==% tools::file_path_sans_ext(basename(f)))

  # normalization maps to [0, 1]
  assert(all(d$NORM_FLUOR >= 0 & d$NORM_FLUOR <= 1, na.rm = TRUE))
  assert(all(d$NORM_DC >= 0 & d$NORM_DC <= 1, na.rm = TRUE))
  assert(max(d$NORM_FLUOR, na.rm = TRUE) == 1)

  # unit conversion seconds -> milliseconds
  assert(isTRUE(all.equal(d$MILLI_SEC, d$SECS * 1000)))

  # CODE filter actually applied (3:6 by default)
  assert(all(d$CODE %in% 3:6))

  # non-existent file -> error
  assert(has_error(read_induction("no_such_file.xlsx"), "does not exist"))

  # batch import
  all = read_all_induction(test_dir, verbose = FALSE)
  assert(nrow(all) > 0)
  assert(all(c("jip", "data.frame") %in% class(all)))
  assert(length(unique(all$SOURCE)) %==% length(xlsx_files))
  assert(!any(duplicated(rownames(all))))   # row names reset after rbind

  # batch import of an empty directory -> error
  empty_dir = tempfile()
  dir.create(empty_dir)
  assert(has_error(read_all_induction(empty_dir)))

  # non-existent directory -> error from list.files (no files found)
  assert(has_error(read_all_induction(tempfile())))
}

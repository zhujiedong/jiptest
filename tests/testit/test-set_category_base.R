# Unit tests for set_category_base()

df = data.frame(
  SOURCE = rep(c("file1", "file2", "file3"), each = 3),
  Value = 1:9,
  stringsAsFactors = FALSE
)

# basic mapping, order follows unique() of SOURCE
out = set_category_base(df, c("Control", "A", "B"))
assert(out$GROUP %==% rep(c("Control", "A", "B"), each = 3))
assert(identical(out$Value, df$Value))  # other columns untouched

# custom column name
out2 = set_category_base(df, c("x", "y", "z"), new_col_name = "TREATMENT")
assert("TREATMENT" %in% colnames(out2))
assert(out2$TREATMENT[1] %==% "x")

# works when SOURCE order differs from category expectations:
# categories follow unique() of SOURCE (here c("b", "a"))
df2 = data.frame(SOURCE = c("b", "a", "b", "a"), stringsAsFactors = FALSE)
out3 = set_category_base(df2, c("first", "second"))
assert(out3$GROUP %==% c("first", "second", "first", "second"))

# errors
assert(has_error(set_category_base(df, c("only", "two"))))            # length mismatch
assert(has_error(set_category_base(df, c(1, 2, 3))))                  # not character
assert(has_error(set_category_base(data.frame(x = 1), "a")))          # no SOURCE column

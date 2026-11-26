# Unit tests for find_time_index()

assert(find_time_index(c(1, 2, 3, 4), 0.0026, "ms") %==% 3L)
assert(find_time_index(c(0.001, 0.002, 0.003, 0.004), 0.0016) %==% 2L)
# tie resolves to the earliest index (which.min semantics)
assert(find_time_index(c(0.001, 0.002, 0.003, 0.004), 0.0025) %==% 2L)

# microseconds conversion
assert(find_time_index(c(1000, 2000, 3000), 0.0024, "us") %==% 2L)

# first and last element
assert(find_time_index(c(1, 5, 9), 0.0009, "ms") %==% 1L)
assert(find_time_index(c(1, 5, 9), 0.0091, "ms") %==% 3L)

# empty input -> NA with a warning
assert(has_warning(find_time_index(numeric(0), 0.001)))
assert(suppressWarnings(find_time_index(numeric(0), 0.001)) %==% NA_integer_)

# invalid inputs
assert(has_error(find_time_index("a", 0.001)))
assert(has_error(find_time_index(c(1, 2), "a")))
assert(has_error(find_time_index(c(1, 2), 1, time_unit = "min")))

///|
test "format_json matches Prettier inline vs expanded object rules" {
  let short_obj = "{\"a\":{\"b\":{\"c\":1}},\"d\":[1,2,3]}"
  assert_eq(
    @json.format_json(short_obj),
    "{ \"a\": { \"b\": { \"c\": 1 } }, \"d\": [1, 2, 3] }\n",
  )
  let wide_obj = "{\"name\":\"moon_prettier\",\"tags\":[\"wasm\",\"formatter\",\"moonbit\"],\"emptyObj\":{},\"emptyArr\":[]}"
  let formatted = @json.format_json(wide_obj)
  let expected =
    #|{
    #|  "name": "moon_prettier",
    #|  "tags": ["wasm", "formatter", "moonbit"],
    #|  "emptyObj": {},
    #|  "emptyArr": []
    #|}
    #|
  assert_eq(formatted, expected)
  assert_eq(@json.format_json(formatted), formatted)
}

///|
test "format_json wraps long arrays by print_width" {
  let input = "[\"alpha\",\"beta\",\"gamma\",\"delta\",\"epsilon\"]"
  let formatted = @json.format_json(input, opts={
    ..@json.JsonPrintOptions::default(),
    print_width: 24,
  })
  let expected =
    #|[
    #|  "alpha",
    #|  "beta",
    #|  "gamma",
    #|  "delta",
    #|  "epsilon"
    #|]
    #|
  assert_eq(formatted, expected)
  assert_eq(
    @json.format_json(formatted, opts={
      ..@json.JsonPrintOptions::default(),
      print_width: 24,
    }),
    formatted,
  )
}

///|
test "format_json preserves JSONC comments and trailing commas" {
  let input =
    #|// tsconfig sample
    #|{
    #|  // strict checking
    #|  "strict": true, // keep enabled
    #|  "include": ["src", "tests",],
    #|}
  let opts = {
    ..@json.JsonPrintOptions::default(),
    jsonc: true,
    trailing_comma: false,
  }
  let formatted = @json.format_json(input, opts~)
  let expected =
    #|// tsconfig sample
    #|{
    #|  // strict checking
    #|  "strict": true, // keep enabled
    #|  "include": ["src", "tests"]
    #|}
    #|
  assert_eq(formatted, expected)
  assert_eq(@json.format_json(formatted, opts~), formatted)
}

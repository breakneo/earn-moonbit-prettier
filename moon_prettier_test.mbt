///|
test "default options match Prettier 3.x defaults" {
  let opts = @moon_prettier.FormatOptions::default()
  assert_eq(opts.print_width, 80)
  assert_eq(opts.tab_width, 2)
  assert_eq(opts.use_tabs, false)
  assert_eq(opts.semi, true)
  assert_eq(opts.single_quote, false)
  assert_eq(opts.trailing_comma, @moon_prettier.TrailingComma::Es5)
  assert_eq(opts.bracket_spacing, true)
  assert_eq(opts.insert_final_newline, true)
}

///|
test "normalized clamps non-positive widths" {
  let bad = {
    ..@moon_prettier.FormatOptions::default(),
    print_width: 0,
    tab_width: -4,
  }
  let good = bad.normalized()
  assert_eq(good.print_width, 1)
  assert_eq(good.tab_width, 1)
}

///|
test "infer_language resolves parser aliases and file extensions" {
  assert_eq(@moon_prettier.infer_language("package.json"), Some(Json))
  assert_eq(@moon_prettier.infer_language("settings.jsonc"), Some(Jsonc))
  assert_eq(@moon_prettier.infer_language("styles/main.CSS"), Some(Css))
  assert_eq(@moon_prettier.infer_language("src/app.js"), Some(JavaScript))
  assert_eq(@moon_prettier.infer_language("src/app.tsx"), Some(TypeScript))
  assert_eq(@moon_prettier.infer_language("README.md"), Some(Markdown))
  assert_eq(@moon_prettier.infer_language("tsconfig.json"), Some(Jsonc))
  assert_eq(@moon_prettier.infer_language("unknown.bin"), None)
}

///|
test "FormatError Show prints exact line and column" {
  let err1 = @moon_prettier.FormatError::syntax("unexpected token", 3, 14)
  assert_eq(err1.to_string(), "SyntaxError(3:14): unexpected token")
  let err2 = @moon_prettier.FormatError::unsupported("cobol")
  assert_eq(err2.to_string(), "UnsupportedLanguage: cobol")
}

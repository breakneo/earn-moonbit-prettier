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
  assert_eq(@moon_prettier.infer_language("tsconfig.json"), Some(Jsonc))
  assert_eq(@moon_prettier.infer_language("styles/main.CSS"), Some(Css))
  assert_eq(@moon_prettier.infer_language("public/index.html"), Some(Html))
  assert_eq(@moon_prettier.infer_language("legacy.htm"), Some(Html))
  assert_eq(@moon_prettier.infer_language("src/app.js"), Some(JavaScript))
  assert_eq(@moon_prettier.infer_language("src/app.tsx"), Some(TypeScript))
  assert_eq(@moon_prettier.infer_language("README.md"), Some(Markdown))
  assert_eq(@moon_prettier.infer_language("unknown.bin"), None)
}

///|
test "FormatError Show prints exact line and column" {
  let err1 = @moon_prettier.FormatError::syntax("unexpected token", 3, 14)
  assert_eq(err1.to_string(), "SyntaxError(3:14): unexpected token")
  let err2 = @moon_prettier.FormatError::unsupported("cobol")
  assert_eq(err2.to_string(), "UnsupportedLanguage: cobol")
}

///|
test "unified format facade handles all supported languages and check()" {
  let json_out = @moon_prettier.format_by_name(
    "{\"a\":1,\"b\":[1,2]}", "a.json",
  )
  assert_eq(json_out, "{ \"a\": 1, \"b\": [1, 2] }\n")
  assert_true(@moon_prettier.check(json_out, Json))
  assert_eq(@moon_prettier.check("{\"a\":1}", Json), false)

  let css_out = @moon_prettier.format_by_name(".a{color:red}", "app.css")
  assert_eq(css_out, ".a {\n  color: red;\n}\n")
  assert_true(@moon_prettier.check(css_out, Css))

  let html_out = @moon_prettier.format_by_name(
    "<DIV class='box'><br></DIV>", "index.html",
  )
  assert_eq(html_out, "<div class=\"box\"><br /></div>\n")
  assert_true(@moon_prettier.check(html_out, Html))

  let ts_out = @moon_prettier.format_by_name(
    "export const sum=(a:number,b:number):number=>a+b", "math.ts",
  )
  assert_eq(
    ts_out, "export const sum = (a: number, b: number): number => a + b;\n",
  )
  assert_true(@moon_prettier.check(ts_out, TypeScript))

  let md_out = @moon_prettier.format_by_name("#  Title\n* item", "doc.md")
  assert_eq(md_out, "# Title\n\n- item\n")
  assert_true(@moon_prettier.check(md_out, Markdown))
  assert_eq(@moon_prettier.version(), "0.1.0")
}

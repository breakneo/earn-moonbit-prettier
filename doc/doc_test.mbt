///|
test "group stays flat when fitting within print_width and breaks otherwise" {
  let items = [@doc.text("alpha"), @doc.text("beta"), @doc.text("gamma")]
  let d = @doc.group(
    @doc.concat([
      @doc.text("["),
      @doc.indent(
        @doc.concat([
          @doc.softline(),
          @doc.join(@doc.concat([@doc.text(","), @doc.line()]), items),
          @doc.if_break(@doc.text(",")),
        ]),
      ),
      @doc.softline(),
      @doc.text("]"),
    ]),
  )
  let wide = @doc.print_doc(d, config={
    ..@doc.PrintConfig::default(),
    print_width: 40,
  })
  assert_eq(wide, "[alpha, beta, gamma]")
  let narrow = @doc.print_doc(d, config={
    ..@doc.PrintConfig::default(),
    print_width: 15,
  })
  assert_eq(narrow, "[\n  alpha,\n  beta,\n  gamma,\n]")
}

///|
test "hardline propagates break to enclosing group" {
  let d = @doc.group(
    @doc.concat([
      @doc.text("{"),
      @doc.indent(
        @doc.concat([
          @doc.line(),
          @doc.text("// comment"),
          @doc.hardline(),
          @doc.text("a: 1"),
        ]),
      ),
      @doc.line(),
      @doc.text("}"),
    ]),
  )
  let rendered = @doc.print_doc(d)
  assert_eq(rendered, "{\n  // comment\n  a: 1\n}")
}

///|
test "line_suffix defers trailing comment until newline" {
  let d = @doc.concat([
    @doc.text("foo"),
    @doc.line_suffix(@doc.text(" // note")),
    @doc.text(";"),
    @doc.hardline(),
    @doc.text("bar;"),
  ])
  assert_eq(@doc.print_doc(d), "foo; // note\nbar;")
}

///|
test "fill wraps prose greedily at print_width" {
  let d = @doc.fill([
    @doc.text("one"),
    @doc.line(),
    @doc.text("two"),
    @doc.line(),
    @doc.text("three"),
    @doc.line(),
    @doc.text("four"),
  ])
  let out = @doc.print_doc(d, config={
    ..@doc.PrintConfig::default(),
    print_width: 10,
  })
  assert_eq(out, "one two\nthree four")
}

///|
test "use_tabs emits tabs instead of spaces and trims trailing spaces" {
  let d = @doc.concat([
    @doc.text("a   "),
    @doc.indent(@doc.concat([@doc.hardline(), @doc.text("b")])),
  ])
  let out = @doc.print_doc(d, config={
    ..@doc.PrintConfig::default(),
    use_tabs: true,
    tab_width: 4,
  })
  assert_eq(out, "a\n\tb")
}

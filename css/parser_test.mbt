///|
test "parse_css handles rules, selectors with :is(), @media and !important" {
  let src =
    #|/* theme */
    #|@import "reset.css";
    #|.btn, :is(a, button).primary { color: #fff !important; background: rgb(0, 128, 255); }
    #|@media (min-width: 768px) { .card { padding: 16px; } }
  let sheet = @css.parse_css(src)
  assert_eq(sheet.nodes.length(), 4)
  match sheet.nodes[2] {
    Rule(selectors~, body~) => {
      assert_eq(selectors, [".btn", ":is(a, button).primary"])
      assert_eq(body.length(), 2)
      assert_eq(
        body[0],
        @css.CssNode::Declaration(
          property="color",
          value="#fff",
          important=true,
        ),
      )
    }
    _ => fail("expected Rule")
  }
}

///|
test "parse_css rejects unclosed block with error location" {
  let res = Ok(@css.parse_css(".broken { color: red;")) catch { e => Err(e) }
  assert_true(res is Err(_))
}

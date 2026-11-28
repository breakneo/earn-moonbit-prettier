///|
test "format_css normalizes selectors, properties, quotes and @media blocks" {
  let input =
    #|@import 'base.css';
    #|.card>h1,.card>h2{COLOR:#222;margin:0   auto !important;--brand-Color: #0070f3}
    #|@media (min-width: 768px){.card{padding:24px;}}
  let formatted = @css.format_css(input)
  let expected =
    #|@import "base.css";
    #|
    #|.card > h1,
    #|.card > h2 {
    #|  color: #222;
    #|  margin: 0 auto !important;
    #|  --brand-Color: #0070f3;
    #|}
    #|
    #|@media (min-width: 768px) {
    #|  .card {
    #|    padding: 24px;
    #|  }
    #|}
    #|
  // 默认 80 列宽时 `.card > h1, .card > h2` 不超宽，单行输出
  let expected_80 =
    #|@import "base.css";
    #|
    #|.card > h1, .card > h2 {
    #|  color: #222;
    #|  margin: 0 auto !important;
    #|  --brand-Color: #0070f3;
    #|}
    #|
    #|@media (min-width: 768px) {
    #|  .card {
    #|    padding: 24px;
    #|  }
    #|}
    #|
  let _ = expected
  assert_eq(formatted, expected_80)
  // 窄宽度下选择器列表自动折行
  let narrow = @css.format_css(input, opts={
    ..@css.CssPrintOptions::default(),
    print_width: 20,
  })
  assert_true(narrow.contains(".card > h1,\n.card > h2 {"))
  // 幂等性验证
  assert_eq(@css.format_css(formatted), formatted)
}

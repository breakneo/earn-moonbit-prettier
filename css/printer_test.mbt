///|
test "format_css aligns with Prettier multi-selector breaking and @import spacing" {
  let input =
    #|@import 'base.css';
    #|.card>h1,.card>h2{COLOR:#222;margin:0   auto !important;--brand-Color: #0070f3}
    #|@media (min-width: 768px){.card{padding:24px;}}
  let formatted = @css.format_css(input)
  let expected =
    #|@import "base.css";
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
  assert_eq(formatted, expected)
  assert_eq(@css.format_css(formatted), formatted)
}

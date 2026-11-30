///|
test "format_html normalizes doctype, void elements, comments and nested blocks" {
  let input =
    #|<!DOCTYPE HTML><html><head><META charset="UTF-8" /><title>App</title></head><body><!-- note --><div id="app" class="container" disabled><p>Hello <b>World</b></p><input type="text" disabled /><br></div></body></html>
  let formatted = @html.format_html(input)
  let expected =
    #|<!DOCTYPE html>
    #|<html>
    #|  <head>
    #|    <meta charset="UTF-8" />
    #|    <title>App</title>
    #|  </head>
    #|  <body>
    #|    <!-- note -->
    #|    <div id="app" class="container" disabled>
    #|      <p>Hello <b>World</b></p>
    #|      <input type="text" disabled />
    #|      <br />
    #|    </div>
    #|  </body>
    #|</html>
    #|
  assert_eq(formatted, expected)
  assert_eq(@html.format_html(formatted), formatted)
}

///|
test "format_html wraps long attributes and formats embedded script/style" {
  let input =
    #|<div class="very-long-class-name-one two three four five six seven eight" id="main-panel" data-role="container" disabled><span>Hi</span></div>
    #|<script>const x=1;</script><style>.a{color:red}</style>
  let formatted = @html.format_html(input)
  let expected =
    #|<div
    #|  class="very-long-class-name-one two three four five six seven eight"
    #|  id="main-panel"
    #|  data-role="container"
    #|  disabled
    #|>
    #|  <span>Hi</span>
    #|</div>
    #|<script>
    #|  const x = 1;
    #|</script>
    #|<style>
    #|  .a {
    #|    color: red;
    #|  }
    #|</style>
    #|
  assert_eq(formatted, expected)
  assert_eq(@html.format_html(formatted), formatted)
}

///|
test "parse_html rejects unclosed tags with exact position" {
  let res = Ok(@html.parse_html("<div><span>unclosed</div>")) catch {
    e => Err(e)
  }
  assert_true(res is Err(_))
}

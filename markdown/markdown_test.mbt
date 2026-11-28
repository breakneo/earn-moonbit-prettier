///|
test "format_markdown aligns with Prettier list marker splitting and fences" {
  let input =
    #|#   Hello   ###
    #|
    #|
    #|*   alpha
    #|+   beta
    #|
    #|~~~js
    #|const x = 1;
    #|~~~
    #|***
    #|>quoted line
  let formatted = @markdown.format_markdown(input)
  let expected =
    #|# Hello
    #|
    #|- alpha
    #|
    #|* beta
    #|
    #|```js
    #|const x = 1;
    #|```
    #|
    #|---
    #|
    #|> quoted line
    #|
  assert_eq(formatted, expected)
  assert_eq(@markdown.format_markdown(formatted), formatted)
}

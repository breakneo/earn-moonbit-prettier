///|
test "format_js aligns with Prettier defaults (semi, double quotes, trailingComma es5)" {
  let input =
    #|import {alpha,beta} from 'pkg';
    #|export function greet(name:string,age:number=18):string{if(age>=18){return 'hello';}else{return "hi";}}
  let formatted = @js.format_js(input)
  let expected =
    #|import { alpha, beta } from "pkg";
    #|export function greet(name: string, age: number = 18): string {
    #|  if (age >= 18) {
    #|    return "hello";
    #|  } else {
    #|    return "hi";
    #|  }
    #|}
    #|
  assert_eq(formatted, expected)
  assert_eq(@js.format_js(formatted), formatted)
}

///|
test "format_js respects single_quote, no-semi, and print_width wrapping" {
  let input = "const cfg = { host: \"localhost\", port: 8080, protocol: \"https\" };"
  let opts = {
    ..@js.JsPrintOptions::default(),
    print_width: 30,
    semi: false,
    single_quote: true,
    trailing_comma: @js.JsTrailingComma::All,
  }
  let formatted = @js.format_js(input, opts~)
  let expected =
    #|const cfg = {
    #|  host: 'localhost',
    #|  port: 8080,
    #|  protocol: 'https',
    #|}
    #|
  assert_eq(formatted, expected)
  assert_eq(@js.format_js(formatted, opts~), formatted)
}

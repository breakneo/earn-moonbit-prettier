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

///|
test "format_js handles for, for-of, switch-case, try-catch-finally and single-stmt if" {
  let input =
    #|function process(items){for(let i=0;i<items.length;i=i+1){if(i===0)continue;switch(items[i]){case 1:break;default:try{run(i);}catch(err){throw err;}finally{done();}}}for(const x of items){log(x);}}
  let formatted = @js.format_js(input)
  let expected =
    #|function process(items) {
    #|  for (let i = 0; i < items.length; i = i + 1) {
    #|    if (i === 0) continue;
    #|    switch (items[i]) {
    #|      case 1:
    #|        break;
    #|      default:
    #|        try {
    #|          run(i);
    #|        } catch (err) {
    #|          throw err;
    #|        } finally {
    #|          done();
    #|        }
    #|    }
    #|  }
    #|  for (const x of items) {
    #|    log(x);
    #|  }
    #|}
    #|
  assert_eq(formatted, expected)
  assert_eq(@js.format_js(formatted), formatted)
}

///|
test "format_js handles classes, prefix/postfix ++/-- and destructuring" {
  let input =
    #|class Base{}class Child extends Base{count:number=0;async load({id,name},[first,second]){const {host,port=80}=cfg;for(const [k,v] of entries){++this.count;}this.count++;}}
  let formatted = @js.format_js(input)
  let expected =
    #|class Base {}
    #|class Child extends Base {
    #|  count: number = 0;
    #|  async load({ id, name }, [first, second]) {
    #|    const { host, port = 80 } = cfg;
    #|    for (const [k, v] of entries) {
    #|      ++this.count;
    #|    }
    #|    this.count++;
    #|  }
    #|}
    #|
  assert_eq(formatted, expected)
  assert_eq(@js.format_js(formatted), formatted)
}

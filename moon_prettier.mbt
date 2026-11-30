///|
/// 返回当前 moon_prettier 版本号
pub fn version() -> String {
  "0.1.0"
}

///|
/// 将顶层配置转换为 JS/TS 尾随逗号枚举
fn to_js_trailing(tc : TrailingComma) -> @js.JsTrailingComma {
  match tc {
    None => @js.JsTrailingComma::None
    Es5 => @js.JsTrailingComma::Es5
    All => @js.JsTrailingComma::All
  }
}

///|
/// 按指定语言与配置格式化源代码（核心统一入口）
pub fn format(
  source : String,
  language : Language,
  options~ : FormatOptions = FormatOptions::default(),
) -> String raise FormatError {
  let opts = options.normalized()
  match language {
    Json =>
      @json.format_json(source, opts={
        print_width: opts.print_width,
        tab_width: opts.tab_width,
        use_tabs: opts.use_tabs,
        jsonc: false,
        trailing_comma: false,
        insert_final_newline: opts.insert_final_newline,
      }) catch {
        JsonParseError(message~, line~, column~) =>
          raise SyntaxError(message~, line~, column~)
      }
    Jsonc =>
      @json.format_json(source, opts={
        print_width: opts.print_width,
        tab_width: opts.tab_width,
        use_tabs: opts.use_tabs,
        jsonc: true,
        trailing_comma: opts.trailing_comma == All,
        insert_final_newline: opts.insert_final_newline,
      }) catch {
        JsonParseError(message~, line~, column~) =>
          raise SyntaxError(message~, line~, column~)
      }
    Css =>
      @css.format_css(source, opts={
        print_width: opts.print_width,
        tab_width: opts.tab_width,
        use_tabs: opts.use_tabs,
        single_quote: opts.single_quote,
        insert_final_newline: opts.insert_final_newline,
      }) catch {
        CssParseError(message~, line~, column~) =>
          raise SyntaxError(message~, line~, column~)
      }
    Html =>
      @html.format_html(source, opts={
        print_width: opts.print_width,
        tab_width: opts.tab_width,
        use_tabs: opts.use_tabs,
        insert_final_newline: opts.insert_final_newline,
      }) catch {
        HtmlParseError(message~, line~, column~) =>
          raise SyntaxError(message~, line~, column~)
      }
    JavaScript | TypeScript =>
      @js.format_js(source, opts={
        print_width: opts.print_width,
        tab_width: opts.tab_width,
        use_tabs: opts.use_tabs,
        semi: opts.semi,
        single_quote: opts.single_quote,
        trailing_comma: to_js_trailing(opts.trailing_comma),
        bracket_spacing: opts.bracket_spacing,
        insert_final_newline: opts.insert_final_newline,
      }) catch {
        JsParseError(message~, line~, column~) =>
          raise SyntaxError(message~, line~, column~)
      }
    Markdown =>
      @markdown.format_markdown(source, opts={
        print_width: opts.print_width,
        tab_width: opts.tab_width,
        use_tabs: opts.use_tabs,
        insert_final_newline: opts.insert_final_newline,
      })
  }
}

///|
/// 根据文件名或解析器名称自动推断语言并格式化
pub fn format_by_name(
  source : String,
  name_or_path : String,
  options~ : FormatOptions = FormatOptions::default(),
) -> String raise FormatError {
  match infer_language(name_or_path) {
    Some(lang) => format(source, lang, options~)
    None => raise UnsupportedLanguage(name_or_path)
  }
}

///|
/// 检查源码是否已满足格式化规范（对齐 `prettier --check`）
pub fn check(
  source : String,
  language : Language,
  options~ : FormatOptions = FormatOptions::default(),
) -> Bool raise FormatError {
  format(source, language, options~) == source
}

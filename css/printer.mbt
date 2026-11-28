///|
/// CSS 打印配置
#derive(Debug, Eq)
pub(all) struct CssPrintOptions {
  print_width : Int32
  tab_width : Int32
  use_tabs : Bool
  single_quote : Bool
  insert_final_newline : Bool
}

///|
pub fn CssPrintOptions::default() -> CssPrintOptions {
  {
    print_width: 80,
    tab_width: 2,
    use_tabs: false,
    single_quote: false,
    insert_final_newline: true,
  }
}

///|
/// 按 single_quote 配置归一化 CSS 字符串引号（若内容包含目标引号则保留原引号）
fn normalize_quotes(raw : String, single_quote : Bool) -> String {
  let target = if single_quote { '\'' } else { '"' }
  let other = if single_quote { '"' } else { '\'' }
  let chars = raw.iter().collect()
  let sb = StringBuilder::StringBuilder()
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    if c == '"' || c == '\'' {
      let start_q = c
      let inner = StringBuilder::StringBuilder()
      let mut has_target = false
      let mut j = i + 1
      let mut closed = false
      while j < chars.length() {
        let ch = chars[j]
        if ch == '\\' && j + 1 < chars.length() {
          inner.write_char('\\')
          inner.write_char(chars[j + 1])
          j = j + 2
          continue
        }
        if ch == start_q {
          closed = true
          break
        }
        if ch == target {
          has_target = true
        }
        inner.write_char(ch)
        j = j + 1
      }
      if closed && start_q == other && !has_target {
        sb.write_char(target)
        sb.write_string(inner.to_string())
        sb.write_char(target)
        i = j + 1
      } else if closed {
        sb.write_char(start_q)
        sb.write_string(inner.to_string())
        sb.write_char(start_q)
        i = j + 1
      } else {
        sb.write_char(c)
        i = i + 1
      }
    } else {
      sb.write_char(c)
      i = i + 1
    }
  }
  sb.to_string()
}

///|
/// 规范化 CSS 逗号及冒号空格（用于值与 @media 参数）
fn normalize_css_value(raw : String, single_quote : Bool) -> String {
  let quoted = normalize_quotes(raw, single_quote)
  let chars = quoted.iter().collect()
  let sb = StringBuilder::StringBuilder()
  let mut in_quote : Char? = None
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    match in_quote {
      Some(q) => {
        sb.write_char(c)
        if c == '\\' && i + 1 < chars.length() {
          i = i + 1
          sb.write_char(chars[i])
        } else if c == q {
          in_quote = None
        }
      }
      None =>
        if c == '"' || c == '\'' {
          in_quote = Some(c)
          sb.write_char(c)
        } else if c == ',' {
          sb.write_char(',')
          while i + 1 < chars.length() && chars[i + 1] == ' ' {
            i = i + 1
          }
          if i + 1 < chars.length() && chars[i + 1] != ')' {
            sb.write_char(' ')
          }
        } else {
          sb.write_char(c)
        }
    }
    i = i + 1
  }
  sb.to_string()
}

///|
fn format_selector(sel : String, single_quote : Bool) -> String {
  let quoted = normalize_quotes(sel, single_quote)
  let chars = quoted.iter().collect()
  let sb = StringBuilder::StringBuilder()
  let mut in_quote : Char? = None
  let mut in_bracket = 0
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    match in_quote {
      Some(q) => {
        sb.write_char(c)
        if c == '\\' && i + 1 < chars.length() {
          i = i + 1
          sb.write_char(chars[i])
        } else if c == q {
          in_quote = None
        }
      }
      None =>
        if c == '"' || c == '\'' {
          in_quote = Some(c)
          sb.write_char(c)
        } else if c == '[' {
          in_bracket = in_bracket + 1
          sb.write_char(c)
        } else if c == ']' {
          if in_bracket > 0 {
            in_bracket = in_bracket - 1
          }
          sb.write_char(c)
        } else if (c == '>' || c == '+' || c == '~') && in_bracket == 0 {
          let current = sb.to_string()
          if !current.is_empty() && !current.has_suffix(" ") {
            sb.write_char(' ')
          }
          sb.write_char(c)
          while i + 1 < chars.length() && chars[i + 1] == ' ' {
            i = i + 1
          }
          if i + 1 < chars.length() {
            sb.write_char(' ')
          }
        } else {
          sb.write_char(c)
        }
    }
    i = i + 1
  }
  sb.to_string()
}

///|
fn split_top_level_commas(value : String) -> Array[String] {
  let chars = value.iter().collect()
  let out : Array[String] = []
  let sb = StringBuilder::StringBuilder()
  let mut paren = 0
  let mut quote : Char? = None
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    match quote {
      Some(q) => {
        sb.write_char(c)
        if c == '\\' && i + 1 < chars.length() {
          i = i + 1
          sb.write_char(chars[i])
        } else if c == q {
          quote = None
        }
      }
      None =>
        if c == '"' || c == '\'' {
          quote = Some(c)
          sb.write_char(c)
        } else if c == '(' {
          paren = paren + 1
          sb.write_char(c)
        } else if c == ')' {
          if paren > 0 {
            paren = paren - 1
          }
          sb.write_char(c)
        } else if c == ',' && paren == 0 {
          let item = normalize_ws(sb.to_string())
          if !item.is_empty() {
            out.push(item)
          }
          sb.reset()
        } else {
          sb.write_char(c)
        }
    }
    i = i + 1
  }
  let tail = normalize_ws(sb.to_string())
  if !tail.is_empty() {
    out.push(tail)
  }
  out
}

///|
fn render_block(body : Array[CssNode], opts : CssPrintOptions) -> @doc.Doc {
  if body.is_empty() {
    return @doc.text("{}")
  }
  let parts : Array[@doc.Doc] = []
  for i = 0; i < body.length(); i = i + 1 {
    if i > 0 {
      parts.push(@doc.hardline())
    }
    parts.push(css_node_to_doc(body[i], opts))
  }
  @doc.concat([
    @doc.text("{"),
    @doc.indent(@doc.concat([@doc.hardline(), @doc.concat(parts)])),
    @doc.hardline(),
    @doc.text("}"),
  ])
}

///|
fn css_node_to_doc(node : CssNode, opts : CssPrintOptions) -> @doc.Doc {
  match node {
    Comment(raw) => @doc.text(raw)
    Declaration(property~, value~, important~) => {
      let prop = if property.has_prefix("--") {
        property
      } else {
        property.to_lower()
      }
      let norm_val = normalize_css_value(value, opts.single_quote)
      let comma_parts = split_top_level_commas(norm_val)
      let suffix = if important { " !important;" } else { ";" }
      if comma_parts.length() > 1 {
        let val_docs : Array[@doc.Doc] = []
        for p in comma_parts {
          val_docs.push(@doc.text(p))
        }
        @doc.group(
          @doc.concat([
            @doc.text(prop),
            @doc.text(":"),
            @doc.indent(
              @doc.concat([
                @doc.line(),
                @doc.join(@doc.concat([@doc.text(","), @doc.line()]), val_docs),
                @doc.text(suffix),
              ]),
            ),
          ]),
        )
      } else {
        @doc.text("\{prop}: \{norm_val}\{suffix}")
      }
    }
    Rule(selectors~, body~) => {
      let sel_docs : Array[@doc.Doc] = []
      for s in selectors {
        sel_docs.push(@doc.text(format_selector(s, opts.single_quote)))
      }
      // 对齐 Prettier CSS 规范：多个选择器时每个选择器独立占行
      let header = @doc.join(
        @doc.concat([@doc.text(","), @doc.hardline()]),
        sel_docs,
      )
      @doc.concat([header, @doc.text(" "), render_block(body, opts)])
    }
    AtRule(name~, params~, body~) => {
      let norm_name = name.to_lower()
      let norm_params = normalize_css_value(params, opts.single_quote)
      let header = if norm_params.is_empty() {
        @doc.text("@\{norm_name}")
      } else {
        @doc.text("@\{norm_name} \{norm_params}")
      }
      match body {
        None => @doc.concat([header, @doc.text(";")])
        Some(items) =>
          @doc.concat([header, @doc.text(" "), render_block(items, opts)])
      }
    }
  }
}

///|
/// 将 Stylesheet 转换为 Doc IR
pub fn stylesheet_to_doc(
  sheet : Stylesheet,
  opts~ : CssPrintOptions = CssPrintOptions::default(),
) -> @doc.Doc {
  let parts : Array[@doc.Doc] = []
  for i = 0; i < sheet.nodes.length(); i = i + 1 {
    if i > 0 {
      parts.push(@doc.hardline())
      match (sheet.nodes[i - 1], sheet.nodes[i]) {
        (Comment(_), _) => ()
        (AtRule(body=None, ..), _) => ()
        _ => parts.push(@doc.hardline())
      }
    }
    parts.push(css_node_to_doc(sheet.nodes[i], opts))
  }
  @doc.concat(parts)
}

///|
/// 格式化 CSS 源代码
pub fn format_css(
  source : String,
  opts~ : CssPrintOptions = CssPrintOptions::default(),
) -> String raise CssParseError {
  let sheet = parse_css(source)
  let ir = stylesheet_to_doc(sheet, opts~)
  let rendered = @doc.print_doc(ir, config={
    print_width: opts.print_width,
    tab_width: opts.tab_width,
    use_tabs: opts.use_tabs,
  })
  if rendered.is_empty() {
    ""
  } else if opts.insert_final_newline {
    rendered + "\n"
  } else {
    rendered
  }
}

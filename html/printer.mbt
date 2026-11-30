///|
/// HTML5 打印配置
#derive(Debug, Eq)
pub(all) struct HtmlPrintOptions {
  print_width : Int32
  tab_width : Int32
  use_tabs : Bool
  insert_final_newline : Bool
}

///|
pub fn HtmlPrintOptions::default() -> HtmlPrintOptions {
  {
    print_width: 80,
    tab_width: 2,
    use_tabs: false,
    insert_final_newline: true,
  }
}

///|
fn format_attr_doc(attr : HtmlAttr) -> @doc.Doc {
  match attr.value {
    None => @doc.text(attr.name)
    Some(v) => {
      let quote = if v.contains_char('"') && !v.contains_char('\'') {
        "'"
      } else {
        "\""
      }
      @doc.text("\{attr.name}=\{quote}\{v}\{quote}")
    }
  }
}

///|
fn format_open_tag(
  tag : String,
  attrs : Array[HtmlAttr],
  is_void_or_self : Bool,
) -> @doc.Doc {
  if attrs.is_empty() {
    if is_void_or_self {
      return @doc.text("<\{tag} />")
    } else {
      return @doc.text("<\{tag}>")
    }
  }
  let attr_docs : Array[@doc.Doc] = []
  for a in attrs {
    attr_docs.push(@doc.line())
    attr_docs.push(format_attr_doc(a))
  }
  let close = if is_void_or_self {
    @doc.if_break(
      @doc.concat([@doc.softline(), @doc.text("/>")]),
      flat_doc=@doc.text(" />"),
    )
  } else {
    @doc.concat([@doc.softline(), @doc.text(">")])
  }
  @doc.group(
    @doc.concat([
      @doc.text("<\{tag}"),
      @doc.indent(@doc.concat(attr_docs)),
      close,
    ]),
  )
}

///|
fn is_inline_node(node : HtmlNode) -> Bool {
  match node {
    Text(..) => true
    Element(tag~, ..) => is_inline_element(tag)
    _ => false
  }
}

///|
fn has_only_inline_nodes(children : Array[HtmlNode]) -> Bool {
  if children.is_empty() {
    return false
  }
  for c in children {
    if !is_inline_node(c) {
      return false
    }
  }
  true
}

///|
fn indent_raw_lines(text : String) -> @doc.Doc {
  let trimmed = text.trim().to_owned()
  if trimmed.is_empty() {
    return @doc.empty()
  }
  let chars = trimmed.iter().collect()
  let lines : Array[@doc.Doc] = []
  let sb = StringBuilder::StringBuilder()
  for c in chars {
    if c == '\n' {
      lines.push(@doc.hardline())
      lines.push(@doc.text(sb.to_string()))
      sb.reset()
    } else if c != '\r' {
      sb.write_char(c)
    }
  }
  let tail = sb.to_string()
  if !tail.is_empty() {
    lines.push(@doc.hardline())
    lines.push(@doc.text(tail))
  }
  @doc.concat(lines)
}

///|
fn split_words(s : String) -> Array[String] {
  let chars = s.iter().collect()
  let out : Array[String] = []
  let sb = StringBuilder::StringBuilder()
  for c in chars {
    if c == ' ' {
      let w = sb.to_string()
      if !w.is_empty() {
        out.push(w)
        sb.reset()
      }
    } else {
      sb.write_char(c)
    }
  }
  let tail = sb.to_string()
  if !tail.is_empty() {
    out.push(tail)
  }
  out
}

///|
fn render_inline_children(
  children : Array[HtmlNode],
  opts : HtmlPrintOptions,
) -> @doc.Doc {
  let fill_parts : Array[@doc.Doc] = []
  for i = 0; i < children.length(); i = i + 1 {
    let child = children[i]
    match child {
      Text(raw~, leading_ws~, trailing_ws~) => {
        let words = split_words(raw)
        if i > 0 {
          if leading_ws {
            fill_parts.push(@doc.line())
          } else {
            fill_parts.push(@doc.empty())
          }
        }
        for wi = 0; wi < words.length(); wi = wi + 1 {
          if wi > 0 {
            fill_parts.push(@doc.line())
          }
          fill_parts.push(@doc.text(words[wi]))
        }
        if i + 1 < children.length() {
          if trailing_ws {
            fill_parts.push(@doc.line())
          }
        }
      }
      _ => {
        let prev_was_text = i > 0 && children[i - 1] is Text(..)
        if i > 0 && !prev_was_text {
          fill_parts.push(@doc.softline())
        }
        fill_parts.push(html_node_to_doc(child, opts))
        if i + 1 < children.length() {
          match children[i + 1] {
            Text(..) => ()
            _ => ()
          }
        }
      }
    }
  }
  @doc.fill(fill_parts)
}

///|
fn html_node_to_doc(node : HtmlNode, opts : HtmlPrintOptions) -> @doc.Doc {
  match node {
    Doctype(raw) => @doc.text(raw)
    Comment(raw) => @doc.text(raw)
    Text(raw~, ..) => @doc.text(raw)
    RawTextElement(tag~, attrs~, raw_body~) => {
      let open_doc = format_open_tag(tag, attrs, false)
      let formatted_inner = if tag == "script" {
        @js.format_js(raw_body, opts={
          ..@js.JsPrintOptions::default(),
          print_width: opts.print_width - opts.tab_width,
          tab_width: opts.tab_width,
          use_tabs: opts.use_tabs,
          insert_final_newline: false,
        }) catch {
          _ => raw_body.trim().to_owned()
        }
      } else {
        @css.format_css(raw_body, opts={
          ..@css.CssPrintOptions::default(),
          print_width: opts.print_width - opts.tab_width,
          tab_width: opts.tab_width,
          use_tabs: opts.use_tabs,
          insert_final_newline: false,
        }) catch {
          _ => raw_body.trim().to_owned()
        }
      }
      if formatted_inner.trim().to_owned().is_empty() {
        @doc.concat([open_doc, @doc.text("</\{tag}>")])
      } else {
        @doc.concat([
          open_doc,
          @doc.indent(indent_raw_lines(formatted_inner)),
          @doc.hardline(),
          @doc.text("</\{tag}>"),
        ])
      }
    }
    Element(tag~, attrs~, children~, self_closing~) => {
      if is_void_element(tag) || (self_closing && children.is_empty()) {
        return format_open_tag(tag, attrs, true)
      }
      let open_doc = format_open_tag(tag, attrs, false)
      let close_doc = @doc.text("</\{tag}>")
      if children.is_empty() {
        return @doc.concat([open_doc, close_doc])
      }
      if has_only_inline_nodes(children) {
        let inline_doc = render_inline_children(children, opts)
        return @doc.group(
          @doc.concat([
            open_doc,
            @doc.indent(@doc.concat([@doc.softline(), inline_doc])),
            @doc.softline(),
            close_doc,
          ]),
        )
      }
      let inner_parts : Array[@doc.Doc] = []
      let mut idx = 0
      while idx < children.length() {
        if is_inline_node(children[idx]) {
          let run : Array[HtmlNode] = []
          while idx < children.length() && is_inline_node(children[idx]) {
            run.push(children[idx])
            idx = idx + 1
          }
          inner_parts.push(@doc.hardline())
          inner_parts.push(@doc.group(render_inline_children(run, opts)))
        } else {
          inner_parts.push(@doc.hardline())
          inner_parts.push(html_node_to_doc(children[idx], opts))
          idx = idx + 1
        }
      }
      @doc.concat([
        open_doc,
        @doc.indent(@doc.concat(inner_parts)),
        @doc.hardline(),
        close_doc,
      ])
    }
  }
}

///|
/// 将 HtmlDocument 转换为 Doc IR
pub fn document_to_doc(
  doc : HtmlDocument,
  opts~ : HtmlPrintOptions = HtmlPrintOptions::default(),
) -> @doc.Doc {
  let parts : Array[@doc.Doc] = []
  for i = 0; i < doc.nodes.length(); i = i + 1 {
    if i > 0 {
      parts.push(@doc.hardline())
    }
    parts.push(html_node_to_doc(doc.nodes[i], opts))
  }
  @doc.concat(parts)
}

///|
/// 格式化 HTML5 源代码
pub fn format_html(
  source : String,
  opts~ : HtmlPrintOptions = HtmlPrintOptions::default(),
) -> String raise HtmlParseError {
  let parsed = parse_html(source)
  let ir = document_to_doc(parsed, opts~)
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

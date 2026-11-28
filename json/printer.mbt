///|
/// JSON / JSONC 打印配置
#derive(Debug, Eq)
pub(all) struct JsonPrintOptions {
  print_width : Int32
  tab_width : Int32
  use_tabs : Bool
  jsonc : Bool
  trailing_comma : Bool
  insert_final_newline : Bool
}

///|
pub fn JsonPrintOptions::default() -> JsonPrintOptions {
  {
    print_width: 80,
    tab_width: 2,
    use_tabs: false,
    jsonc: false,
    trailing_comma: false,
    insert_final_newline: true,
  }
}

///|
fn render_comment(c : Comment) -> @doc.Doc {
  // 多行块注释使用 literalline 保持内部排版，不额外缩进
  if c.kind == Block && c.raw.contains_char('\n') {
    let lines : Array[@doc.Doc] = []
    let chars = c.raw.iter().collect()
    let mut start = 0
    for i = 0; i < chars.length(); i = i + 1 {
      if chars[i] == '\n' {
        let seg = String::from_array(chars[start:i])
        lines.push(@doc.text(seg))
        lines.push(@doc.literalline())
        start = i + 1
      }
    }
    if start <= chars.length() {
      lines.push(@doc.text(String::from_array(chars[start:chars.length()])))
    }
    @doc.concat(lines)
  } else {
    @doc.text(c.raw)
  }
}

///|
fn array_should_break(items : Array[ArrayItem]) -> Bool {
  for item in items {
    if !item.leading_comments.is_empty() || item.trailing_comment is Some(_) {
      return true
    }
  }
  false
}

///|
fn object_should_break(
  members : Array[Member],
  dangling_comments : Array[Comment],
) -> Bool {
  if !dangling_comments.is_empty() {
    return true
  }
  for m in members {
    if !m.leading_comments.is_empty() || m.trailing_comment is Some(_) {
      return true
    }
  }
  false
}

///|
fn node_to_doc(node : JsonNode, opts : JsonPrintOptions) -> @doc.Doc {
  match node {
    Null => @doc.text("null")
    Bool(true) => @doc.text("true")
    Bool(false) => @doc.text("false")
    Number(raw) => @doc.text(raw)
    StringLit(raw) => @doc.text(raw)
    Array(items~, dangling_comments~) => {
      if items.is_empty() && dangling_comments.is_empty() {
        return @doc.text("[]")
      }
      if items.is_empty() {
        let inner : Array[@doc.Doc] = []
        for i = 0; i < dangling_comments.length(); i = i + 1 {
          if i > 0 {
            inner.push(@doc.hardline())
          }
          inner.push(render_comment(dangling_comments[i]))
        }
        return @doc.concat([
          @doc.text("["),
          @doc.indent(@doc.concat([@doc.hardline(), @doc.concat(inner)])),
          @doc.hardline(),
          @doc.text("]"),
        ])
      }
      let force_break = array_should_break(items) ||
        !dangling_comments.is_empty()
      let parts : Array[@doc.Doc] = []
      for i = 0; i < items.length(); i = i + 1 {
        let item = items[i]
        if i > 0 {
          parts.push(@doc.line())
        }
        for c in item.leading_comments {
          parts.push(render_comment(c))
          parts.push(@doc.hardline())
        }
        parts.push(node_to_doc(item.value, opts))
        let is_last = i + 1 == items.length()
        if !is_last {
          parts.push(@doc.text(","))
        } else if opts.jsonc && opts.trailing_comma {
          parts.push(@doc.if_break(@doc.text(",")))
        }
        match item.trailing_comment {
          Some(tc) =>
            parts.push(
              @doc.line_suffix(
                @doc.concat([@doc.text(" "), render_comment(tc)]),
              ),
            )
          None => ()
        }
      }
      for c in dangling_comments {
        parts.push(@doc.hardline())
        parts.push(render_comment(c))
      }
      @doc.group(
        @doc.concat([
          @doc.text("["),
          @doc.indent(@doc.concat([@doc.softline(), @doc.concat(parts)])),
          @doc.softline(),
          @doc.text("]"),
        ]),
        should_break=force_break,
      )
    }
    Object(members~, dangling_comments~, multiline~) => {
      if members.is_empty() && dangling_comments.is_empty() {
        return @doc.text("{}")
      }
      if members.is_empty() {
        let inner : Array[@doc.Doc] = []
        for i = 0; i < dangling_comments.length(); i = i + 1 {
          if i > 0 {
            inner.push(@doc.hardline())
          }
          inner.push(render_comment(dangling_comments[i]))
        }
        return @doc.concat([
          @doc.text("{"),
          @doc.indent(@doc.concat([@doc.hardline(), @doc.concat(inner)])),
          @doc.hardline(),
          @doc.text("}"),
        ])
      }
      // 对齐 Prettier JSON/JSONC 规则：尊重源码首行换行意图，含注释或超宽时展开
      let force_break = multiline ||
        object_should_break(members, dangling_comments)
      let parts : Array[@doc.Doc] = []
      for i = 0; i < members.length(); i = i + 1 {
        let m = members[i]
        if i > 0 {
          parts.push(@doc.line())
        }
        for c in m.leading_comments {
          parts.push(render_comment(c))
          parts.push(@doc.hardline())
        }
        parts.push(@doc.text(m.key_raw))
        parts.push(@doc.text(": "))
        parts.push(node_to_doc(m.value, opts))
        let is_last = i + 1 == members.length()
        if !is_last {
          parts.push(@doc.text(","))
        } else if opts.jsonc && opts.trailing_comma {
          parts.push(@doc.if_break(@doc.text(",")))
        }
        match m.trailing_comment {
          Some(tc) =>
            parts.push(
              @doc.line_suffix(
                @doc.concat([@doc.text(" "), render_comment(tc)]),
              ),
            )
          None => ()
        }
      }
      for c in dangling_comments {
        parts.push(@doc.hardline())
        parts.push(render_comment(c))
      }
      @doc.group(
        @doc.concat([
          @doc.text("{"),
          @doc.indent(@doc.concat([@doc.line(), @doc.concat(parts)])),
          @doc.line(),
          @doc.text("}"),
        ]),
        should_break=force_break,
      )
    }
  }
}

///|
/// 将解析后的 JsonDocument 转换为 Doc IR
pub fn document_to_doc(
  doc : JsonDocument,
  opts~ : JsonPrintOptions = JsonPrintOptions::default(),
) -> @doc.Doc {
  let parts : Array[@doc.Doc] = []
  for c in doc.leading_comments {
    parts.push(render_comment(c))
    parts.push(@doc.hardline())
  }
  parts.push(node_to_doc(doc.root, opts))
  for c in doc.trailing_comments {
    parts.push(@doc.hardline())
    parts.push(render_comment(c))
  }
  @doc.concat(parts)
}

///|
/// 格式化 JSON 或 JSONC 源代码
pub fn format_json(
  source : String,
  opts~ : JsonPrintOptions = JsonPrintOptions::default(),
) -> String raise JsonParseError {
  let parsed = parse_json(source, jsonc=opts.jsonc)
  let ir = document_to_doc(parsed, opts~)
  let rendered = @doc.print_doc(ir, config={
    print_width: opts.print_width,
    tab_width: opts.tab_width,
    use_tabs: opts.use_tabs,
  })
  if opts.insert_final_newline {
    rendered + "\n"
  } else {
    rendered
  }
}

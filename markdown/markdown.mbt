///|
/// Markdown 块级 AST 节点
#derive(Debug, Eq)
pub(all) enum MdBlock {
  Heading(level~ : Int32, text~ : String)
  ThematicBreak
  CodeFence(lang~ : String, lines~ : Array[String])
  Blockquote(Array[String])
  UnorderedList(Array[String])
  OrderedList(Array[(Int32, String)])
  Paragraph(Array[String])
}

///|
/// Markdown 文档 AST
#derive(Debug, Eq)
pub(all) struct MdDocument {
  blocks : Array[MdBlock]
}

///|
/// Markdown 打印配置
#derive(Debug, Eq)
pub(all) struct MdPrintOptions {
  print_width : Int32
  tab_width : Int32
  use_tabs : Bool
  insert_final_newline : Bool
}

///|
pub fn MdPrintOptions::default() -> MdPrintOptions {
  {
    print_width: 80,
    tab_width: 2,
    use_tabs: false,
    insert_final_newline: true,
  }
}

///|
fn split_lines(source : String) -> Array[String] {
  let chars = source.iter().collect()
  let out : Array[String] = []
  let sb = StringBuilder::StringBuilder()
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    if c == '\r' {
      if i + 1 < chars.length() && chars[i + 1] == '\n' {
        i = i + 1
      }
      out.push(sb.to_string())
      sb.reset()
    } else if c == '\n' {
      out.push(sb.to_string())
      sb.reset()
    } else {
      sb.write_char(c)
    }
    i = i + 1
  }
  out.push(sb.to_string())
  out
}

///|
fn trim_spaces(s : String) -> String {
  let chars = s.iter().collect()
  let mut start = 0
  let mut end = chars.length()
  while start < end && (chars[start] == ' ' || chars[start] == '\t') {
    start = start + 1
  }
  while end > start && (chars[end - 1] == ' ' || chars[end - 1] == '\t') {
    end = end - 1
  }
  String::from_array(chars[start:end])
}

///|
fn trim_end_spaces(s : String) -> String {
  let chars = s.iter().collect()
  let mut end = chars.length()
  while end > 0 && (chars[end - 1] == ' ' || chars[end - 1] == '\t') {
    end = end - 1
  }
  String::from_array(chars[:end])
}

///|
fn parse_heading(trimmed : String) -> (Int32, String)? {
  let chars = trimmed.iter().collect()
  let mut level = 0
  while level < chars.length() && level < 6 && chars[level] == '#' {
    level = level + 1
  }
  if level == 0 || level >= chars.length() || chars[level] != ' ' {
    return None
  }
  let mut end = chars.length()
  // 去掉可选闭合 `###`
  while end > level && chars[end - 1] == ' ' {
    end = end - 1
  }
  let mut hash_end = end
  while hash_end > level && chars[hash_end - 1] == '#' {
    hash_end = hash_end - 1
  }
  if hash_end < end && hash_end > level && chars[hash_end - 1] == ' ' {
    end = hash_end
  }
  let content = trim_spaces(String::from_array(chars[level:end]))
  Some((level, content))
}

///|
fn is_thematic_break(trimmed : String) -> Bool {
  let chars = trimmed.iter().collect()
  let mut marker : Char? = None
  let mut count = 0
  for c in chars {
    if c == ' ' || c == '\t' {
      continue
    }
    if c == '-' || c == '*' || c == '_' {
      match marker {
        None => {
          marker = Some(c)
          count = 1
        }
        Some(m) if m == c => count = count + 1
        _ => return false
      }
    } else {
      return false
    }
  }
  count >= 3
}

///|
fn parse_fence_open(trimmed : String) -> (Char, Int32, String)? {
  let chars = trimmed.iter().collect()
  if chars.length() < 3 {
    return None
  }
  let ch = chars[0]
  if ch != '`' && ch != '~' {
    return None
  }
  let mut count = 0
  while count < chars.length() && chars[count] == ch {
    count = count + 1
  }
  if count < 3 {
    return None
  }
  let lang = trim_spaces(String::from_array(chars[count:]))
  Some((ch, count, lang))
}

///|
fn is_fence_close(trimmed : String, marker : Char, min_len : Int32) -> Bool {
  let chars = trimmed.iter().collect()
  let mut count = 0
  for c in chars {
    if c == marker {
      count = count + 1
    } else if c == ' ' || c == '\t' {
      continue
    } else {
      return false
    }
  }
  count >= min_len
}

///|
fn parse_unordered_item(trimmed : String) -> (Char, String)? {
  let chars = trimmed.iter().collect()
  if chars.length() >= 2 &&
    (chars[0] == '-' || chars[0] == '*' || chars[0] == '+') &&
    (chars[1] == ' ' || chars[1] == '\t') {
    Some((chars[0], trim_spaces(String::from_array(chars[2:]))))
  } else {
    None
  }
}

///|
fn parse_ordered_item(trimmed : String) -> (Int32, String)? {
  let chars = trimmed.iter().collect()
  let mut i = 0
  let mut num = 0
  while i < chars.length() && chars[i].is_ascii_digit() {
    num = num * 10 + (chars[i].to_int() - '0'.to_int())
    i = i + 1
  }
  if i > 0 &&
    i + 1 < chars.length() &&
    (chars[i] == '.' || chars[i] == ')') &&
    (chars[i + 1] == ' ' || chars[i + 1] == '\t') {
    Some((num, trim_spaces(String::from_array(chars[i + 2:]))))
  } else {
    None
  }
}

///|
/// 解析 Markdown 文本为块级 AST
pub fn parse_markdown(source : String) -> MdDocument {
  let lines = split_lines(source)
  let blocks : Array[MdBlock] = []
  let mut i = 0
  while i < lines.length() {
    let trimmed = trim_spaces(lines[i])
    if trimmed.is_empty() {
      i = i + 1
      continue
    }
    match parse_fence_open(trimmed) {
      Some((marker, count, lang)) => {
        i = i + 1
        let code_lines : Array[String] = []
        while i < lines.length() {
          if is_fence_close(trim_spaces(lines[i]), marker, count) {
            i = i + 1
            break
          }
          code_lines.push(trim_end_spaces(lines[i]))
          i = i + 1
        }
        blocks.push(CodeFence(lang~, lines=code_lines))
        continue
      }
      None => ()
    }
    match parse_heading(trimmed) {
      Some((level, text)) => {
        blocks.push(Heading(level~, text~))
        i = i + 1
        continue
      }
      None => ()
    }
    if is_thematic_break(trimmed) {
      blocks.push(ThematicBreak)
      i = i + 1
      continue
    }
    if trimmed.has_prefix(">") {
      let q_lines : Array[String] = []
      while i < lines.length() {
        let t = trim_spaces(lines[i])
        if !t.has_prefix(">") {
          break
        }
        let chars = t.iter().collect()
        let content = if chars.length() > 1 && chars[1] == ' ' {
          trim_spaces(String::from_array(chars[2:]))
        } else {
          trim_spaces(String::from_array(chars[1:]))
        }
        q_lines.push(content)
        i = i + 1
      }
      blocks.push(Blockquote(q_lines))
      continue
    }
    match parse_unordered_item(trimmed) {
      Some((first_marker, _)) => {
        let items : Array[String] = []
        while i < lines.length() {
          match parse_unordered_item(trim_spaces(lines[i])) {
            Some((m, item)) if m == first_marker => {
              items.push(item)
              i = i + 1
            }
            _ => break
          }
        }
        blocks.push(UnorderedList(items))
        continue
      }
      None => ()
    }
    match parse_ordered_item(trimmed) {
      Some(_) => {
        let items : Array[(Int32, String)] = []
        while i < lines.length() {
          match parse_ordered_item(trim_spaces(lines[i])) {
            Some(item) => {
              items.push(item)
              i = i + 1
            }
            None => break
          }
        }
        blocks.push(OrderedList(items))
        continue
      }
      None => ()
    }
    // 普通段落
    let para_lines : Array[String] = []
    while i < lines.length() {
      let t = trim_spaces(lines[i])
      if t.is_empty() ||
        parse_fence_open(t) is Some(_) ||
        parse_heading(t) is Some(_) ||
        is_thematic_break(t) ||
        t.has_prefix(">") ||
        parse_unordered_item(t) is Some(_) ||
        parse_ordered_item(t) is Some(_) {
        break
      }
      para_lines.push(t)
      i = i + 1
    }
    if !para_lines.is_empty() {
      blocks.push(Paragraph(para_lines))
    }
  }
  { blocks, }
}

///|
fn block_to_doc(block : MdBlock, alt_bullet : Bool) -> @doc.Doc {
  match block {
    Heading(level~, text~) => @doc.text(String::make(level, '#') + " " + text)
    ThematicBreak => @doc.text("---")
    CodeFence(lang~, lines~) => {
      let parts : Array[@doc.Doc] = [@doc.text("```" + lang)]
      for line in lines {
        parts.push(@doc.literalline())
        parts.push(@doc.text(line))
      }
      parts.push(@doc.literalline())
      parts.push(@doc.text("```"))
      @doc.concat(parts)
    }
    Blockquote(lines) => {
      let parts : Array[@doc.Doc] = []
      for i = 0; i < lines.length(); i = i + 1 {
        if i > 0 {
          parts.push(@doc.hardline())
        }
        if lines[i].is_empty() {
          parts.push(@doc.text(">"))
        } else {
          parts.push(@doc.text("> " + lines[i]))
        }
      }
      @doc.concat(parts)
    }
    UnorderedList(items) => {
      let bullet = if alt_bullet { "* " } else { "- " }
      let parts : Array[@doc.Doc] = []
      for i = 0; i < items.length(); i = i + 1 {
        if i > 0 {
          parts.push(@doc.hardline())
        }
        parts.push(@doc.text(bullet + items[i]))
      }
      @doc.concat(parts)
    }
    OrderedList(items) => {
      let parts : Array[@doc.Doc] = []
      for i = 0; i < items.length(); i = i + 1 {
        if i > 0 {
          parts.push(@doc.hardline())
        }
        let (num, text) = items[i]
        parts.push(@doc.text("\{num}. \{text}"))
      }
      @doc.concat(parts)
    }
    Paragraph(lines) => {
      let parts : Array[@doc.Doc] = []
      for i = 0; i < lines.length(); i = i + 1 {
        if i > 0 {
          parts.push(@doc.hardline())
        }
        parts.push(@doc.text(lines[i]))
      }
      @doc.concat(parts)
    }
  }
}

///|
/// 将 Markdown 文档格式化为 Prettier 风格字符串
pub fn format_markdown(
  source : String,
  opts~ : MdPrintOptions = MdPrintOptions::default(),
) -> String {
  let doc_ast = parse_markdown(source)
  let parts : Array[@doc.Doc] = []
  let mut prev_was_ul = false
  let mut alt = false
  for i = 0; i < doc_ast.blocks.length(); i = i + 1 {
    if i > 0 {
      parts.push(@doc.hardline())
      parts.push(@doc.hardline())
    }
    let is_ul = doc_ast.blocks[i] is UnorderedList(_)
    if is_ul && prev_was_ul {
      alt = !alt
    } else if !is_ul {
      alt = false
    }
    parts.push(block_to_doc(doc_ast.blocks[i], alt))
    prev_was_ul = is_ul
  }
  let rendered = @doc.print_doc(@doc.concat(parts), config={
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

///|
priv struct HtmlParser {
  chars : Array[Char]
  mut pos : Int32
  mut line : Int32
  mut col : Int32
}

///|
fn HtmlParser::new(source : String) -> HtmlParser {
  { chars: source.iter().collect(), pos: 0, line: 1, col: 1, }
}

///|
fn HtmlParser::peek(self : HtmlParser) -> Char? {
  if self.pos < self.chars.length() {
    Some(self.chars[self.pos])
  } else {
    None
  }
}

///|
fn HtmlParser::peek_at(self : HtmlParser, offset : Int32) -> Char? {
  let idx = self.pos + offset
  if idx >= 0 && idx < self.chars.length() {
    Some(self.chars[idx])
  } else {
    None
  }
}

///|
fn HtmlParser::advance(self : HtmlParser) -> Char? {
  match self.peek() {
    None => None
    Some(c) => {
      self.pos = self.pos + 1
      if c == '\n' {
        self.line = self.line + 1
        self.col = 1
      } else {
        self.col = self.col + 1
      }
      Some(c)
    }
  }
}

///|
fn HtmlParser::starts_with_ci(self : HtmlParser, pat : String) -> Bool {
  let pchars = pat.iter().collect()
  if self.pos + pchars.length() > self.chars.length() {
    return false
  }
  for i = 0; i < pchars.length(); i = i + 1 {
    let a = self.chars[self.pos + i].to_ascii_lowercase()
    let b = pchars[i].to_ascii_lowercase()
    if a != b {
      return false
    }
  }
  true
}

///|
fn HtmlParser::starts_with_exact(self : HtmlParser, pat : String) -> Bool {
  let pchars = pat.iter().collect()
  if self.pos + pchars.length() > self.chars.length() {
    return false
  }
  for i = 0; i < pchars.length(); i = i + 1 {
    if self.chars[self.pos + i] != pchars[i] {
      return false
    }
  }
  true
}

///|
fn is_html_ws(c : Char) -> Bool {
  c == ' ' || c == '\t' || c == '\r' || c == '\n'
}

///|
fn HtmlParser::skip_ws(self : HtmlParser) -> Unit {
  while true {
    match self.peek() {
      Some(c) if is_html_ws(c) => {
        let _ = self.advance()
      }
      _ => break
    }
  }
}

///|
fn is_tag_name_char(c : Char) -> Bool {
  c.is_ascii_alphabetic() ||
  c.is_ascii_digit() ||
  c == '-' ||
  c == '_' ||
  c == ':'
}

///|
fn is_attr_name_char(c : Char) -> Bool {
  !is_html_ws(c) &&
  c != '=' &&
  c != '>' &&
  c != '/' &&
  c != '<' &&
  c != '"' &&
  c != '\''
}

///|
fn HtmlParser::read_comment(self : HtmlParser) -> String raise HtmlParseError {
  let start_line = self.line
  let start_col = self.col
  for _i = 0; _i < 4; _i = _i + 1 {
    let _ = self.advance()
  }
  let sb = StringBuilder::StringBuilder()
  sb.write_string("<!--")
  while true {
    if self.peek() is None {
      raise HtmlParseError(
        message="Unterminated HTML comment",
        line=start_line,
        column=start_col,
      )
    }
    if self.starts_with_exact("-->") {
      let _ = self.advance()
      let _ = self.advance()
      let _ = self.advance()
      sb.write_string("-->")
      break
    }
    match self.advance() {
      Some(c) => sb.write_char(c)
      None => break
    }
  }
  sb.to_string()
}

///|
fn HtmlParser::read_doctype(self : HtmlParser) -> String raise HtmlParseError {
  let start_line = self.line
  let start_col = self.col
  let _ = self.advance() // '<'
  let _ = self.advance() // '!'
  let kw = StringBuilder::StringBuilder()
  for _i = 0; _i < 7; _i = _i + 1 {
    match self.advance() {
      Some(c) => kw.write_char(c)
      None => break
    }
  }
  self.skip_ws()
  let rest = StringBuilder::StringBuilder()
  let mut closed = false
  while true {
    match self.advance() {
      None => break
      Some('>') => {
        closed = true
        break
      }
      Some(c) => rest.write_char(c)
    }
  }
  if !closed {
    raise HtmlParseError(
      message="Unterminated DOCTYPE declaration",
      line=start_line,
      column=start_col,
    )
  }
  let body = rest.to_string().trim().to_owned().to_lower()
  if body.is_empty() {
    "<!" + kw.to_string() + ">"
  } else {
    "<!" + kw.to_string() + " " + body + ">"
  }
}

///|
fn HtmlParser::read_attr_value(
  self : HtmlParser,
) -> String raise HtmlParseError {
  self.skip_ws()
  let start_line = self.line
  let start_col = self.col
  match self.peek() {
    Some('"') | Some('\'') => {
      let q = match self.advance() {
        Some(c) => c
        None => '"'
      }
      let sb = StringBuilder::StringBuilder()
      let mut closed = false
      while true {
        match self.advance() {
          None => break
          Some(c) if c == q => {
            closed = true
            break
          }
          Some(c) => sb.write_char(c)
        }
      }
      if !closed {
        raise HtmlParseError(
          message="Unterminated attribute string",
          line=start_line,
          column=start_col,
        )
      }
      sb.to_string()
    }
    _ => {
      let sb = StringBuilder::StringBuilder()
      while true {
        match self.peek() {
          None => break
          Some(c) if is_html_ws(c) || c == '>' => break
          Some(c) => {
            let _ = self.advance()
            sb.write_char(c)
          }
        }
      }
      sb.to_string()
    }
  }
}

///|
fn HtmlParser::read_raw_text_until(
  self : HtmlParser,
  tag : String,
) -> String raise HtmlParseError {
  let start_line = self.line
  let start_col = self.col
  let close_pat = "</" + tag
  let sb = StringBuilder::StringBuilder()
  let mut closed = false
  while self.peek() is Some(_) {
    if self.starts_with_ci(close_pat) {
      let mut k = self.pos + close_pat.length()
      while k < self.chars.length() && is_html_ws(self.chars[k]) {
        k = k + 1
      }
      if k < self.chars.length() && self.chars[k] == '>' {
        while self.pos <= k {
          let _ = self.advance()
        }
        closed = true
        break
      }
    }
    match self.advance() {
      Some(c) => sb.write_char(c)
      None => break
    }
  }
  if !closed {
    raise HtmlParseError(
      message="Unclosed <\{tag}> element",
      line=start_line,
      column=start_col,
    )
  }
  sb.to_string()
}

///|
fn normalize_text_chunk(raw : String) -> HtmlNode? {
  let chars = raw.iter().collect()
  let mut i = 0
  let mut leading_ws = false
  while i < chars.length() && is_html_ws(chars[i]) {
    leading_ws = true
    i = i + 1
  }
  if i == chars.length() {
    return None
  }
  let mut end = chars.length()
  let mut trailing_ws = false
  while end > i && is_html_ws(chars[end - 1]) {
    trailing_ws = true
    end = end - 1
  }
  let sb = StringBuilder::StringBuilder()
  let mut in_ws = false
  for j = i; j < end; j = j + 1 {
    if is_html_ws(chars[j]) {
      in_ws = true
    } else {
      if in_ws {
        sb.write_char(' ')
        in_ws = false
      }
      sb.write_char(chars[j])
    }
  }
  Some(Text(raw=sb.to_string(), leading_ws~, trailing_ws~))
}

///|
fn HtmlParser::parse_nodes(
  self : HtmlParser,
  stop_tag : String?,
) -> Array[HtmlNode] raise HtmlParseError {
  let nodes : Array[HtmlNode] = []
  while true {
    match self.peek() {
      None =>
        match stop_tag {
          Some(t) =>
            raise HtmlParseError(
              message="Unclosed <\{t}> element",
              line=self.line,
              column=self.col,
            )
          None => break
        }
      Some('<') =>
        if self.starts_with_exact("<!--") {
          nodes.push(Comment(self.read_comment()))
        } else if self.starts_with_ci("<!doctype") {
          nodes.push(Doctype(self.read_doctype()))
        } else if self.peek_at(1) == Some('/') {
          // 闭合标签
          let close_line = self.line
          let close_col = self.col
          let _ = self.advance() // '<'
          let _ = self.advance() // '/'
          let cname_sb = StringBuilder::StringBuilder()
          while true {
            match self.peek() {
              Some(c) if is_tag_name_char(c) => {
                let _ = self.advance()
                cname_sb.write_char(c)
              }
              _ => break
            }
          }
          self.skip_ws()
          if self.peek() != Some('>') {
            raise HtmlParseError(
              message="Expected '>' in closing tag",
              line=self.line,
              column=self.col,
            )
          }
          let _ = self.advance()
          let cname = cname_sb.to_string().to_lower()
          match stop_tag {
            Some(expected) if expected == cname => break
            Some(expected) =>
              raise HtmlParseError(
                message="Mismatched closing tag </\{cname}>, expected </\{expected}>",
                line=close_line,
                column=close_col,
              )
            None =>
              raise HtmlParseError(
                message="Unexpected closing tag </\{cname}>",
                line=close_line,
                column=close_col,
              )
          }
        } else {
          // 开始标签
          let tag_line = self.line
          let tag_col = self.col
          let _ = self.advance() // '<'
          let tag_sb = StringBuilder::StringBuilder()
          while true {
            match self.peek() {
              Some(c) if is_tag_name_char(c) => {
                let _ = self.advance()
                tag_sb.write_char(c)
              }
              _ => break
            }
          }
          let tag = tag_sb.to_string().to_lower()
          if tag.is_empty() {
            raise HtmlParseError(
              message="Expected HTML tag name",
              line=tag_line,
              column=tag_col,
            )
          }
          let attrs : Array[HtmlAttr] = []
          let mut self_closing = false
          while true {
            self.skip_ws()
            match self.peek() {
              None =>
                raise HtmlParseError(
                  message="Unclosed start tag <\{tag}>",
                  line=tag_line,
                  column=tag_col,
                )
              Some('>') => {
                let _ = self.advance()
                break
              }
              Some('/') if self.peek_at(1) == Some('>') => {
                let _ = self.advance()
                let _ = self.advance()
                self_closing = true
                break
              }
              _ => {
                let aname_sb = StringBuilder::StringBuilder()
                while true {
                  match self.peek() {
                    Some(c) if is_attr_name_char(c) => {
                      let _ = self.advance()
                      aname_sb.write_char(c)
                    }
                    _ => break
                  }
                }
                let aname = aname_sb.to_string().to_lower()
                if aname.is_empty() {
                  raise HtmlParseError(
                    message="Unexpected character in attribute list",
                    line=self.line,
                    column=self.col,
                  )
                }
                self.skip_ws()
                let aval = if self.peek() == Some('=') {
                  let _ = self.advance()
                  Some(self.read_attr_value())
                } else {
                  None
                }
                attrs.push({ name: aname, value: aval, })
              }
            }
          }
          if tag == "script" || tag == "style" {
            let raw_body = if self_closing {
              ""
            } else {
              self.read_raw_text_until(tag)
            }
            nodes.push(RawTextElement(tag~, attrs~, raw_body~))
          } else if is_void_element(tag) || self_closing {
            nodes.push(Element(tag~, attrs~, children=[], self_closing=true))
          } else {
            let children = self.parse_nodes(Some(tag))
            nodes.push(Element(tag~, attrs~, children~, self_closing=false))
          }
        }
      Some(_) => {
        let sb = StringBuilder::StringBuilder()
        while true {
          match self.peek() {
            None | Some('<') => break
            Some(c) => {
              let _ = self.advance()
              sb.write_char(c)
            }
          }
        }
        match normalize_text_chunk(sb.to_string()) {
          Some(t) => nodes.push(t)
          None => ()
        }
      }
    }
  }
  nodes
}

///|
/// 解析 HTML5 文档为 AST
pub fn parse_html(source : String) -> HtmlDocument raise HtmlParseError {
  let parser = HtmlParser::new(source)
  let nodes = parser.parse_nodes(None)
  { nodes, }
}

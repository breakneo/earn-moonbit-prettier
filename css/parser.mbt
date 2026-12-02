///|
priv struct CssParser {
  chars : Array[Char]
  mut pos : Int32
  mut line : Int32
  mut col : Int32
}

///|
fn CssParser::new(source : String) -> CssParser {
  { chars: source.iter().collect(), pos: 0, line: 1, col: 1, }
}

///|
fn CssParser::peek(self : CssParser) -> Char? {
  if self.pos < self.chars.length() {
    Some(self.chars[self.pos])
  } else {
    None
  }
}

///|
fn CssParser::peek_next(self : CssParser) -> Char? {
  if self.pos + 1 < self.chars.length() {
    Some(self.chars[self.pos + 1])
  } else {
    None
  }
}

///|
fn CssParser::advance(self : CssParser) -> Char? {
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
fn CssParser::skip_ws(self : CssParser) -> Unit {
  while true {
    match self.peek() {
      Some(' ') | Some('\t') | Some('\r') | Some('\n') => {
        let _ = self.advance()
      }
      _ => break
    }
  }
}

///|
fn CssParser::read_comment(self : CssParser) -> String raise CssParseError {
  let start_line = self.line
  let start_col = self.col
  let sb = StringBuilder::StringBuilder()
  let _ = self.advance() // '/'
  let _ = self.advance() // '*'
  sb.write_string("/*")
  let mut closed = false
  while true {
    match self.advance() {
      None => break
      Some('*') if self.peek() == Some('/') => {
        let _ = self.advance()
        sb.write_string("*/")
        closed = true
        break
      }
      Some(c) => sb.write_char(c)
    }
  }
  if !closed {
    raise CssParseError(
      message="Unterminated CSS comment",
      line=start_line,
      column=start_col,
    )
  }
  sb.to_string()
}

///|
fn CssParser::read_quoted(
  self : CssParser,
  quote : Char,
  sb : StringBuilder,
) -> Unit raise CssParseError {
  let start_line = self.line
  let start_col = self.col
  let _ = self.advance()
  sb.write_char(quote)
  let mut closed = false
  while true {
    match self.advance() {
      None => break
      Some('\\') => {
        sb.write_char('\\')
        match self.advance() {
          Some(esc) => sb.write_char(esc)
          None => break
        }
      }
      Some(c) if c == quote => {
        sb.write_char(c)
        closed = true
        break
      }
      Some(c) => sb.write_char(c)
    }
  }
  if !closed {
    raise CssParseError(
      message="Unterminated CSS string literal",
      line=start_line,
      column=start_col,
    )
  }
}

///|
fn normalize_ws(s : String) -> String {
  let chars = s.iter().collect()
  let sb = StringBuilder::StringBuilder()
  let mut in_ws = false
  let mut in_quote : Char? = None
  let mut started = false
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
          if in_ws && started {
            sb.write_char(' ')
          }
          in_ws = false
          started = true
          in_quote = Some(c)
          sb.write_char(c)
        } else if c == ' ' || c == '\t' || c == '\r' || c == '\n' {
          in_ws = true
        } else {
          if in_ws && started {
            sb.write_char(' ')
          }
          in_ws = false
          started = true
          sb.write_char(c)
        }
    }
    i = i + 1
  }
  sb.to_string()
}

///|
/// 拆分顶层逗号分隔的选择器列表，保护括号内的逗号（如 `:is(a, b)`）
fn split_selectors(raw : String) -> Array[String] {
  let chars = raw.iter().collect()
  let out : Array[String] = []
  let sb = StringBuilder::StringBuilder()
  let mut paren = 0
  let mut bracket = 0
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
        } else if c == '[' {
          bracket = bracket + 1
          sb.write_char(c)
        } else if c == ']' {
          if bracket > 0 {
            bracket = bracket - 1
          }
          sb.write_char(c)
        } else if c == ',' && paren == 0 && bracket == 0 {
          let sel = normalize_ws(sb.to_string())
          if !sel.is_empty() {
            out.push(sel)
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
/// 将声明文本按顶层第一个冒号拆分为 property 与 value（处理 `!important`）
fn parse_declaration_text(
  raw : String,
  line : Int32,
  col : Int32,
) -> CssNode raise CssParseError {
  let chars = raw.iter().collect()
  let mut colon_idx = -1
  let mut paren = 0
  let mut quote : Char? = None
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    match quote {
      Some(q) =>
        if c == '\\' && i + 1 < chars.length() {
          i = i + 1
        } else if c == q {
          quote = None
        }
      None =>
        if c == '"' || c == '\'' {
          quote = Some(c)
        } else if c == '(' {
          paren = paren + 1
        } else if c == ')' {
          if paren > 0 {
            paren = paren - 1
          }
        } else if c == ':' && paren == 0 {
          colon_idx = i
          break
        }
    }
    i = i + 1
  }
  if colon_idx < 0 {
    raise CssParseError(
      message="Invalid CSS declaration (missing ':')",
      line~,
      column=col,
    )
  }
  let prop = normalize_ws(String::from_array(chars[:colon_idx]))
  let val_raw = normalize_ws(String::from_array(chars[colon_idx + 1:]))
  let lower_val = val_raw.to_lower()
  let (value, important) = if lower_val.has_suffix("!important") {
    let cut = val_raw.length() - 10
    let val_chars = val_raw.iter().collect()
    let trimmed = normalize_ws(String::from_array(val_chars[:cut]))
    (trimmed, true)
  } else if lower_val.has_suffix("! important") {
    let cut = val_raw.length() - 11
    let val_chars = val_raw.iter().collect()
    let trimmed = normalize_ws(String::from_array(val_chars[:cut]))
    (trimmed, true)
  } else {
    (val_raw, false)
  }
  Declaration(property=prop, value~, important~)
}

///|
fn CssParser::parse_at_rule(self : CssParser) -> CssNode raise CssParseError {
  let _ = self.advance() // '@'
  let name_sb = StringBuilder::StringBuilder()
  while true {
    match self.peek() {
      Some(c) if c.is_ascii_alphabetic() ||
        c.is_ascii_digit() ||
        c == '-' ||
        c == '_' => {
        let _ = self.advance()
        name_sb.write_char(c)
      }
      _ => break
    }
  }
  let name = name_sb.to_string()
  let params_sb = StringBuilder::StringBuilder()
  let mut paren = 0
  while true {
    match self.peek() {
      None => break
      Some('"') => self.read_quoted('"', params_sb)
      Some('\'') => self.read_quoted('\'', params_sb)
      Some('/') if self.peek_next() == Some('*') =>
        raise CssParseError(
          message="Unsupported inline comment inside selector/declaration value (fail-closed to preserve comments)",
          line=self.line,
          column=self.col,
        )
      Some('(') => {
        paren = paren + 1
        let _ = self.advance()
        params_sb.write_char('(')
      }
      Some(')') => {
        if paren > 0 {
          paren = paren - 1
        }
        let _ = self.advance()
        params_sb.write_char(')')
      }
      Some(';') if paren == 0 => {
        let _ = self.advance()
        return AtRule(
          name~,
          params=normalize_ws(params_sb.to_string()),
          body=None,
        )
      }
      Some('{') if paren == 0 => {
        let _ = self.advance()
        let body = self.parse_block_items()
        return AtRule(
          name~,
          params=normalize_ws(params_sb.to_string()),
          body=Some(body),
        )
      }
      Some(c) => {
        let _ = self.advance()
        params_sb.write_char(c)
      }
    }
  }
  AtRule(name~, params=normalize_ws(params_sb.to_string()), body=None)
}

///|
fn CssParser::parse_block_items(
  self : CssParser,
) -> Array[CssNode] raise CssParseError {
  let items : Array[CssNode] = []
  while true {
    self.skip_ws()
    match self.peek() {
      None =>
        raise CssParseError(
          message="Unclosed '{' block",
          line=self.line,
          column=self.col,
        )
      Some('}') => {
        let _ = self.advance()
        break
      }
      Some(';') => {
        let _ = self.advance()
      }
      Some('/') if self.peek_next() == Some('*') =>
        items.push(Comment(self.read_comment()))
      Some('@') => items.push(self.parse_at_rule())
      _ => {
        let start_line = self.line
        let start_col = self.col
        let buf = StringBuilder::StringBuilder()
        let mut paren = 0
        let mut is_nested_rule = false
        while true {
          match self.peek() {
            None => break
            Some('"') => self.read_quoted('"', buf)
            Some('\'') => self.read_quoted('\'', buf)
            Some('/') if self.peek_next() == Some('*') =>
              raise CssParseError(
                message="Unsupported inline comment inside selector/declaration value (fail-closed to preserve comments)",
                line=self.line,
                column=self.col,
              )
            Some('(') => {
              paren = paren + 1
              let _ = self.advance()
              buf.write_char('(')
            }
            Some(')') => {
              if paren > 0 {
                paren = paren - 1
              }
              let _ = self.advance()
              buf.write_char(')')
            }
            Some('{') if paren == 0 => {
              let _ = self.advance()
              is_nested_rule = true
              break
            }
            Some(';') if paren == 0 => {
              let _ = self.advance()
              break
            }
            Some('}') if paren == 0 => break
            Some(c) => {
              let _ = self.advance()
              buf.write_char(c)
            }
          }
        }
        let text = normalize_ws(buf.to_string())
        if is_nested_rule {
          let body = self.parse_block_items()
          items.push(Rule(selectors=split_selectors(text), body~))
        } else if !text.is_empty() {
          items.push(parse_declaration_text(text, start_line, start_col))
        }
      }
    }
  }
  items
}

///|
/// 解析 CSS 样式表文本为 AST
pub fn parse_css(source : String) -> Stylesheet raise CssParseError {
  let parser = CssParser::new(source)
  let nodes : Array[CssNode] = []
  while true {
    parser.skip_ws()
    match parser.peek() {
      None => break
      Some(';') => {
        let _ = parser.advance()
      }
      Some('/') if parser.peek_next() == Some('*') =>
        nodes.push(Comment(parser.read_comment()))
      Some('@') => nodes.push(parser.parse_at_rule())
      Some('}') =>
        raise CssParseError(
          message="Unexpected '}'",
          line=parser.line,
          column=parser.col,
        )
      _ => {
        let start_line = parser.line
        let start_col = parser.col
        let sel_sb = StringBuilder::StringBuilder()
        let mut paren = 0
        let mut found_brace = false
        while true {
          match parser.peek() {
            None => break
            Some('"') => parser.read_quoted('"', sel_sb)
            Some('\'') => parser.read_quoted('\'', sel_sb)
            Some('/') if parser.peek_next() == Some('*') =>
              raise CssParseError(
                message="Unsupported inline comment inside selector/declaration value (fail-closed to preserve comments)",
                line=parser.line,
                column=parser.col,
              )
            Some('(') => {
              paren = paren + 1
              let _ = parser.advance()
              sel_sb.write_char('(')
            }
            Some(')') => {
              if paren > 0 {
                paren = paren - 1
              }
              let _ = parser.advance()
              sel_sb.write_char(')')
            }
            Some('{') if paren == 0 => {
              let _ = parser.advance()
              found_brace = true
              break
            }
            Some(c) => {
              let _ = parser.advance()
              sel_sb.write_char(c)
            }
          }
        }
        if !found_brace {
          raise CssParseError(
            message="Expected '{' after CSS selector",
            line=start_line,
            column=start_col,
          )
        }
        let body = parser.parse_block_items()
        nodes.push(Rule(selectors=split_selectors(sel_sb.to_string()), body~))
      }
    }
  }
  { nodes, }
}

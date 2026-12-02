///|
#derive(Eq)
priv enum TokenKind {
  LBrace
  RBrace
  LBracket
  RBracket
  Colon
  Comma
  Str(String)
  Num(String)
  TrueLit
  FalseLit
  NullLit
  CommentTok(Comment)
  Eof
}

///|
priv struct Token {
  kind : TokenKind
  line : Int32
  column : Int32
  end_line : Int32
}

///|
priv struct Lexer {
  chars : Array[Char]
  mut pos : Int32
  mut line : Int32
  mut col : Int32
  allow_comments : Bool
}

///|
fn Lexer::new(source : String, allow_comments : Bool) -> Lexer {
  { chars: source.iter().collect(), pos: 0, line: 1, col: 1, allow_comments, }
}

///|
fn Lexer::peek(self : Lexer) -> Char? {
  if self.pos < self.chars.length() {
    Some(self.chars[self.pos])
  } else {
    None
  }
}

///|
fn Lexer::peek_next(self : Lexer) -> Char? {
  if self.pos + 1 < self.chars.length() {
    Some(self.chars[self.pos + 1])
  } else {
    None
  }
}

///|
fn Lexer::advance(self : Lexer) -> Char? {
  match self.peek() {
    None => None
    Some(ch) => {
      self.pos = self.pos + 1
      if ch == '\n' {
        self.line = self.line + 1
        self.col = 1
      } else {
        self.col = self.col + 1
      }
      Some(ch)
    }
  }
}

///|
fn Lexer::skip_ws(self : Lexer) -> Unit {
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
fn Lexer::read_string(self : Lexer) -> Token raise JsonParseError {
  let start_line = self.line
  let start_col = self.col
  let sb = StringBuilder::StringBuilder()
  let _ = self.advance() // opening '"'
  sb.write_char('"')
  let mut closed = false
  while true {
    match self.advance() {
      None =>
        raise JsonParseError(
          message="Unterminated string literal",
          line=start_line,
          column=start_col,
        )
      Some('"') => {
        sb.write_char('"')
        closed = true
        break
      }
      Some('\\') => {
        sb.write_char('\\')
        match self.advance() {
          None =>
            raise JsonParseError(
              message="Unterminated escape sequence",
              line=self.line,
              column=self.col,
            )
          Some(esc) =>
            match esc {
              '"' | '\\' | '/' | 'b' | 'f' | 'n' | 'r' | 't' =>
                sb.write_char(esc)
              'u' => {
                sb.write_char('u')
                for _i = 0; _i < 4; _i = _i + 1 {
                  match self.advance() {
                    Some(h) if h.is_ascii_hexdigit() => sb.write_char(h)
                    _ =>
                      raise JsonParseError(
                        message="Invalid unicode escape in string",
                        line=self.line,
                        column=self.col,
                      )
                  }
                }
              }
              _ =>
                raise JsonParseError(
                  message="Invalid escape character '\\\{esc}'",
                  line=self.line,
                  column=self.col,
                )
            }
        }
      }
      Some(ch) => {
        if ch.to_int() < 0x20 {
          raise JsonParseError(
            message="Unescaped control character in string",
            line=self.line,
            column=self.col,
          )
        }
        sb.write_char(ch)
      }
    }
  }
  if !closed {
    raise JsonParseError(
      message="Unterminated string literal",
      line=start_line,
      column=start_col,
    )
  }
  {
    kind: Str(sb.to_string()),
    line: start_line,
    column: start_col,
    end_line: self.line,
  }
}

///|
fn Lexer::read_number(self : Lexer) -> Token raise JsonParseError {
  let start_line = self.line
  let start_col = self.col
  let sb = StringBuilder::StringBuilder()
  if self.peek() == Some('-') {
    let _ = self.advance()
    sb.write_char('-')
  }
  match self.peek() {
    Some('0') => {
      let _ = self.advance()
      sb.write_char('0')
      match self.peek() {
        Some(d) if d.is_ascii_digit() =>
          raise JsonParseError(
            message="Leading zeros are not allowed in JSON numbers",
            line=self.line,
            column=self.col,
          )
        _ => ()
      }
    }
    Some(d) if d >= '1' && d <= '9' =>
      while true {
        match self.peek() {
          Some(c) if c.is_ascii_digit() => {
            let _ = self.advance()
            sb.write_char(c)
          }
          _ => break
        }
      }
    _ =>
      raise JsonParseError(
        message="Invalid number literal",
        line=start_line,
        column=start_col,
      )
  }
  if self.peek() == Some('.') {
    let _ = self.advance()
    sb.write_char('.')
    let mut digits = 0
    while true {
      match self.peek() {
        Some(c) if c.is_ascii_digit() => {
          let _ = self.advance()
          sb.write_char(c)
          digits = digits + 1
        }
        _ => break
      }
    }
    if digits == 0 {
      raise JsonParseError(
        message="Expected digit after decimal point",
        line=self.line,
        column=self.col,
      )
    }
  }
  if self.peek() == Some('e') || self.peek() == Some('E') {
    let exp_ch = match self.advance() {
      Some(c) => c
      None => 'e'
    }
    sb.write_char(exp_ch)
    if self.peek() == Some('+') || self.peek() == Some('-') {
      match self.advance() {
        Some(sign) => sb.write_char(sign)
        None => ()
      }
    }
    let mut exp_digits = 0
    while true {
      match self.peek() {
        Some(c) if c.is_ascii_digit() => {
          let _ = self.advance()
          sb.write_char(c)
          exp_digits = exp_digits + 1
        }
        _ => break
      }
    }
    if exp_digits == 0 {
      raise JsonParseError(
        message="Expected exponent digits",
        line=self.line,
        column=self.col,
      )
    }
  }
  {
    kind: Num(sb.to_string()),
    line: start_line,
    column: start_col,
    end_line: self.line,
  }
}

///|
fn Lexer::read_comment(self : Lexer) -> Token raise JsonParseError {
  let start_line = self.line
  let start_col = self.col
  if !self.allow_comments {
    raise JsonParseError(
      message="Comments are not allowed in strict JSON (use jsonc parser)",
      line=start_line,
      column=start_col,
    )
  }
  let _ = self.advance() // '/'
  match self.peek() {
    Some('/') => {
      let _ = self.advance()
      let sb = StringBuilder::StringBuilder()
      sb.write_string("//")
      while true {
        match self.peek() {
          None | Some('\n') | Some('\r') => break
          Some(c) => {
            let _ = self.advance()
            sb.write_char(c)
          }
        }
      }
      let c : Comment = {
        kind: Line,
        raw: sb.to_string(),
        start_line,
        end_line: self.line,
      }
      {
        kind: CommentTok(c),
        line: start_line,
        column: start_col,
        end_line: self.line,
      }
    }
    Some('*') => {
      let _ = self.advance()
      let sb = StringBuilder::StringBuilder()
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
        raise JsonParseError(
          message="Unterminated block comment",
          line=start_line,
          column=start_col,
        )
      }
      let c : Comment = {
        kind: Block,
        raw: sb.to_string(),
        start_line,
        end_line: self.line,
      }
      {
        kind: CommentTok(c),
        line: start_line,
        column: start_col,
        end_line: self.line,
      }
    }
    _ =>
      raise JsonParseError(
        message="Unexpected '/'",
        line=start_line,
        column=start_col,
      )
  }
}

///|
fn Lexer::tokenize(self : Lexer) -> Array[Token] raise JsonParseError {
  let tokens : Array[Token] = []
  while true {
    self.skip_ws()
    let line = self.line
    let col = self.col
    match self.peek() {
      None => {
        tokens.push({ kind: Eof, line, column: col, end_line: line, })
        break
      }
      Some('{') => {
        let _ = self.advance()
        tokens.push({ kind: LBrace, line, column: col, end_line: line, })
      }
      Some('}') => {
        let _ = self.advance()
        tokens.push({ kind: RBrace, line, column: col, end_line: line, })
      }
      Some('[') => {
        let _ = self.advance()
        tokens.push({ kind: LBracket, line, column: col, end_line: line, })
      }
      Some(']') => {
        let _ = self.advance()
        tokens.push({ kind: RBracket, line, column: col, end_line: line, })
      }
      Some(':') => {
        let _ = self.advance()
        tokens.push({ kind: Colon, line, column: col, end_line: line, })
      }
      Some(',') => {
        let _ = self.advance()
        tokens.push({ kind: Comma, line, column: col, end_line: line, })
      }
      Some('"') => tokens.push(self.read_string())
      Some('/') => tokens.push(self.read_comment())
      Some(c) if c == '-' || c.is_ascii_digit() =>
        tokens.push(self.read_number())
      Some(c) if c.is_ascii_alphabetic() => {
        let sb = StringBuilder::StringBuilder()
        while true {
          match self.peek() {
            Some(ch) if ch.is_ascii_alphabetic() => {
              let _ = self.advance()
              sb.write_char(ch)
            }
            _ => break
          }
        }
        let word = sb.to_string()
        let kind = match word {
          "true" => TokenKind::TrueLit
          "false" => TokenKind::FalseLit
          "null" => TokenKind::NullLit
          _ =>
            raise JsonParseError(
              message="Unexpected identifier '\{word}'",
              line~,
              column=col,
            )
        }
        tokens.push({ kind, line, column: col, end_line: self.line, })
      }
      Some(other) => {
        let _ = self.peek_next()
        raise JsonParseError(
          message="Unexpected character '\{other}'",
          line~,
          column=col,
        )
      }
    }
  }
  tokens
}

///|
priv struct Parser {
  tokens : Array[Token]
  mut idx : Int32
  allow_trailing_commas : Bool
}

///|
fn Parser::peek(self : Parser) -> Token {
  self.tokens[self.idx]
}

///|
fn Parser::advance(self : Parser) -> Token {
  let tok = self.tokens[self.idx]
  if self.idx + 1 < self.tokens.length() {
    self.idx = self.idx + 1
  }
  tok
}

///|
fn Parser::collect_comments(self : Parser) -> Array[Comment] {
  let out : Array[Comment] = []
  while true {
    match self.peek().kind {
      CommentTok(c) => {
        let _ = self.advance()
        out.push(c)
      }
      _ => break
    }
  }
  out
}

///|
/// 收集与当前元素处于同一行的单个尾随注释
fn Parser::take_same_line_comment(self : Parser, end_line : Int32) -> Comment? {
  match self.peek().kind {
    CommentTok(c) if c.start_line == end_line => {
      let _ = self.advance()
      Some(c)
    }
    _ => None
  }
}

///|
fn Parser::parse_value(self : Parser) -> (JsonNode, Int32) raise JsonParseError {
  let tok = self.peek()
  match tok.kind {
    NullLit => {
      let _ = self.advance()
      (Null, tok.end_line)
    }
    TrueLit => {
      let _ = self.advance()
      (Bool(true), tok.end_line)
    }
    FalseLit => {
      let _ = self.advance()
      (Bool(false), tok.end_line)
    }
    Num(raw) => {
      let _ = self.advance()
      (Number(raw), tok.end_line)
    }
    Str(raw) => {
      let _ = self.advance()
      (StringLit(raw), tok.end_line)
    }
    LBracket => self.parse_array()
    LBrace => self.parse_object()
    _ =>
      raise JsonParseError(
        message="Expected JSON value",
        line=tok.line,
        column=tok.column,
      )
  }
}

///|
fn Parser::parse_array(self : Parser) -> (JsonNode, Int32) raise JsonParseError {
  let _ = self.advance() // '['
  let items : Array[ArrayItem] = []
  let mut dangling : Array[Comment] = []
  while true {
    let leading = self.collect_comments()
    if self.peek().kind == RBracket {
      let close_tok = self.advance()
      if items.is_empty() {
        dangling = leading
      } else {
        for c in leading {
          dangling.push(c)
        }
      }
      return (Array(items~, dangling_comments=dangling), close_tok.end_line)
    }
    let (val, val_end_line) = self.parse_value()
    let mut trailing = self.take_same_line_comment(val_end_line)
    let before_comma = self.collect_comments()
    if self.peek().kind == Comma {
      let comma_tok = self.advance()
      if trailing is None {
        trailing = self.take_same_line_comment(comma_tok.end_line)
      }
      items.push({
        value: val,
        leading_comments: leading,
        trailing_comment: trailing,
      })
      for c in before_comma {
        dangling.push(c)
      }
      let next_comments = self.collect_comments()
      if self.peek().kind == RBracket {
        if !self.allow_trailing_commas {
          raise JsonParseError(
            message="Trailing comma is not allowed in strict JSON",
            line=comma_tok.line,
            column=comma_tok.column,
          )
        }
        let close_tok = self.advance()
        for c in next_comments {
          dangling.push(c)
        }
        return (Array(items~, dangling_comments=dangling), close_tok.end_line)
      }
      // 把预读的注释留给下一个元素（回退 idx）
      self.idx = self.idx - next_comments.length()
    } else if self.peek().kind == RBracket {
      let close_tok = self.advance()
      items.push({
        value: val,
        leading_comments: leading,
        trailing_comment: trailing,
      })
      for c in before_comma {
        dangling.push(c)
      }
      return (Array(items~, dangling_comments=dangling), close_tok.end_line)
    } else {
      let t = self.peek()
      raise JsonParseError(
        message="Expected ',' or ']' in array",
        line=t.line,
        column=t.column,
      )
    }
  }
  (Array(items~, dangling_comments=dangling), 1)
}

///|
fn Parser::parse_object(
  self : Parser,
) -> (JsonNode, Int32) raise JsonParseError {
  let open_tok = self.advance() // '{'
  let members : Array[Member] = []
  let mut dangling : Array[Comment] = []
  let mut multiline = false
  while true {
    let leading = self.collect_comments()
    if self.peek().kind == RBrace {
      let close_tok = self.advance()
      if members.is_empty() {
        dangling = leading
      } else {
        for c in leading {
          dangling.push(c)
        }
      }
      return (
        Object(members~, dangling_comments=dangling, multiline~),
        close_tok.end_line,
      )
    }
    let key_tok = self.peek()
    if members.is_empty() && key_tok.line > open_tok.end_line {
      multiline = true
    }
    let key_raw = match key_tok.kind {
      Str(raw) => {
        let _ = self.advance()
        raw
      }
      _ =>
        raise JsonParseError(
          message="Expected string key in object",
          line=key_tok.line,
          column=key_tok.column,
        )
    }
    match self.peek().kind {
      CommentTok(_) =>
        raise JsonParseError(
          message="Unsupported inline comment between object key and value (fail-closed to preserve comments)",
          line=self.peek().line,
          column=self.peek().column,
        )
      _ => ()
    }
    let colon_tok = self.peek()
    if colon_tok.kind != Colon {
      raise JsonParseError(
        message="Expected ':' after object key",
        line=colon_tok.line,
        column=colon_tok.column,
      )
    }
    let _ = self.advance()
    match self.peek().kind {
      CommentTok(_) =>
        raise JsonParseError(
          message="Unsupported inline comment between object key and value (fail-closed to preserve comments)",
          line=self.peek().line,
          column=self.peek().column,
        )
      _ => ()
    }
    let (val, val_end_line) = self.parse_value()
    let mut trailing = self.take_same_line_comment(val_end_line)
    let before_comma = self.collect_comments()
    if self.peek().kind == Comma {
      let comma_tok = self.advance()
      if trailing is None {
        trailing = self.take_same_line_comment(comma_tok.end_line)
      }
      members.push({
        key_raw,
        value: val,
        leading_comments: leading,
        trailing_comment: trailing,
      })
      for c in before_comma {
        dangling.push(c)
      }
      let next_comments = self.collect_comments()
      if self.peek().kind == RBrace {
        if !self.allow_trailing_commas {
          raise JsonParseError(
            message="Trailing comma is not allowed in strict JSON",
            line=comma_tok.line,
            column=comma_tok.column,
          )
        }
        let close_tok = self.advance()
        for c in next_comments {
          dangling.push(c)
        }
        return (
          Object(members~, dangling_comments=dangling, multiline~),
          close_tok.end_line,
        )
      }
      self.idx = self.idx - next_comments.length()
    } else if self.peek().kind == RBrace {
      let close_tok = self.advance()
      members.push({
        key_raw,
        value: val,
        leading_comments: leading,
        trailing_comment: trailing,
      })
      for c in before_comma {
        dangling.push(c)
      }
      return (
        Object(members~, dangling_comments=dangling, multiline~),
        close_tok.end_line,
      )
    } else {
      let t = self.peek()
      raise JsonParseError(
        message="Expected ',' or '}' in object",
        line=t.line,
        column=t.column,
      )
    }
  }
  (Object(members~, dangling_comments=dangling, multiline~), 1)
}

///|
/// 解析 JSON 或 JSONC 文本为保注释 AST
pub fn parse_json(
  source : String,
  jsonc~ : Bool = false,
) -> JsonDocument raise JsonParseError {
  let lexer = Lexer::new(source, jsonc)
  let tokens = lexer.tokenize()
  let parser : Parser = { tokens, idx: 0, allow_trailing_commas: jsonc, }
  let leading = parser.collect_comments()
  let (root, _) = parser.parse_value()
  let trailing = parser.collect_comments()
  let eof_tok = parser.peek()
  if eof_tok.kind != Eof {
    raise JsonParseError(
      message="Unexpected trailing content after JSON value",
      line=eof_tok.line,
      column=eof_tok.column,
    )
  }
  { leading_comments: leading, root, trailing_comments: trailing, }
}

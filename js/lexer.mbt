///|
#derive(Eq)
priv enum TokKind {
  Ident(String)
  Num(String)
  Str(String, Char)
  Template(String)
  Comment(JsComment)
  LParen
  RParen
  LBrace
  RBrace
  LBracket
  RBracket
  Comma
  Dot
  Spread
  OptChain
  Colon
  Semi
  Question
  Arrow
  Op(String)
  Eof
}

///|
priv struct Tok {
  kind : TokKind
  line : Int32
  col : Int32
}

///|
priv struct JsLexer {
  chars : Array[Char]
  mut pos : Int32
  mut line : Int32
  mut col : Int32
}

///|
fn JsLexer::new(source : String) -> JsLexer {
  { chars: source.iter().collect(), pos: 0, line: 1, col: 1, }
}

///|
fn JsLexer::peek(self : JsLexer) -> Char? {
  if self.pos < self.chars.length() {
    Some(self.chars[self.pos])
  } else {
    None
  }
}

///|
fn JsLexer::peek_at(self : JsLexer, offset : Int32) -> Char? {
  let idx = self.pos + offset
  if idx >= 0 && idx < self.chars.length() {
    Some(self.chars[idx])
  } else {
    None
  }
}

///|
fn JsLexer::advance(self : JsLexer) -> Char? {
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
fn is_ident_start(c : Char) -> Bool {
  c.is_ascii_alphabetic() || c == '_' || c == '$'
}

///|
fn is_ident_part(c : Char) -> Bool {
  is_ident_start(c) || c.is_ascii_digit()
}

///|
fn JsLexer::tokenize(self : JsLexer) -> Array[Tok] raise JsParseError {
  let out : Array[Tok] = []
  while true {
    while true {
      match self.peek() {
        Some(' ') | Some('\t') | Some('\r') | Some('\n') => {
          let _ = self.advance()
        }
        _ => break
      }
    }
    let line = self.line
    let col = self.col
    match self.peek() {
      None => {
        out.push({ kind: Eof, line, col, })
        break
      }
      Some('/') if self.peek_at(1) == Some('/') => {
        let sb = StringBuilder::StringBuilder()
        let _ = self.advance()
        let _ = self.advance()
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
        out.push({
          kind: Comment({ is_line: true, raw: sb.to_string(), line, }),
          line,
          col,
        })
      }
      Some('/') if self.peek_at(1) == Some('*') => {
        let sb = StringBuilder::StringBuilder()
        let _ = self.advance()
        let _ = self.advance()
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
          raise JsParseError(
            message="Unterminated block comment",
            line~,
            column=col,
          )
        }
        out.push({
          kind: Comment({ is_line: false, raw: sb.to_string(), line, }),
          line,
          col,
        })
      }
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
            Some('\\') => {
              sb.write_char('\\')
              match self.advance() {
                Some(esc) => sb.write_char(esc)
                None => break
              }
            }
            Some(c) if c == q => {
              closed = true
              break
            }
            Some(c) => sb.write_char(c)
          }
        }
        if !closed {
          raise JsParseError(
            message="Unterminated string literal",
            line~,
            column=col,
          )
        }
        out.push({ kind: Str(sb.to_string(), q), line, col, })
      }
      Some('`') => {
        let _ = self.advance()
        let sb = StringBuilder::StringBuilder()
        sb.write_char('`')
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
            Some('`') => {
              sb.write_char('`')
              closed = true
              break
            }
            Some(c) => sb.write_char(c)
          }
        }
        if !closed {
          raise JsParseError(
            message="Unterminated template literal",
            line~,
            column=col,
          )
        }
        out.push({ kind: Template(sb.to_string()), line, col, })
      }
      Some(c) if c.is_ascii_digit() => {
        let sb = StringBuilder::StringBuilder()
        while true {
          match self.peek() {
            Some(ch) if ch.is_ascii_alphabetic() ||
              ch.is_ascii_digit() ||
              ch == '.' ||
              ch == '_' => {
              let _ = self.advance()
              sb.write_char(ch)
            }
            _ => break
          }
        }
        out.push({ kind: Num(sb.to_string()), line, col, })
      }
      Some(c) if is_ident_start(c) => {
        let sb = StringBuilder::StringBuilder()
        while true {
          match self.peek() {
            Some(ch) if is_ident_part(ch) => {
              let _ = self.advance()
              sb.write_char(ch)
            }
            _ => break
          }
        }
        out.push({ kind: Ident(sb.to_string()), line, col, })
      }
      Some('(') => {
        let _ = self.advance()
        out.push({ kind: LParen, line, col, })
      }
      Some(')') => {
        let _ = self.advance()
        out.push({ kind: RParen, line, col, })
      }
      Some('{') => {
        let _ = self.advance()
        out.push({ kind: LBrace, line, col, })
      }
      Some('}') => {
        let _ = self.advance()
        out.push({ kind: RBrace, line, col, })
      }
      Some('[') => {
        let _ = self.advance()
        out.push({ kind: LBracket, line, col, })
      }
      Some(']') => {
        let _ = self.advance()
        out.push({ kind: RBracket, line, col, })
      }
      Some(',') => {
        let _ = self.advance()
        out.push({ kind: Comma, line, col, })
      }
      Some(':') => {
        let _ = self.advance()
        out.push({ kind: Colon, line, col, })
      }
      Some(';') => {
        let _ = self.advance()
        out.push({ kind: Semi, line, col, })
      }
      Some('.') if self.peek_at(1) == Some('.') && self.peek_at(2) == Some('.') => {
        let _ = self.advance()
        let _ = self.advance()
        let _ = self.advance()
        out.push({ kind: Spread, line, col, })
      }
      Some('.') => {
        let _ = self.advance()
        out.push({ kind: Dot, line, col, })
      }
      Some('?') if self.peek_at(1) == Some('.') => {
        let _ = self.advance()
        let _ = self.advance()
        out.push({ kind: OptChain, line, col, })
      }
      Some('?') if self.peek_at(1) == Some('?') => {
        let _ = self.advance()
        let _ = self.advance()
        out.push({ kind: Op("??"), line, col, })
      }
      Some('?') => {
        let _ = self.advance()
        out.push({ kind: Question, line, col, })
      }
      Some('=') if self.peek_at(1) == Some('>') => {
        let _ = self.advance()
        let _ = self.advance()
        out.push({ kind: Arrow, line, col, })
      }
      Some('=') if self.peek_at(1) == Some('=') && self.peek_at(2) == Some('=') => {
        let _ = self.advance()
        let _ = self.advance()
        let _ = self.advance()
        out.push({ kind: Op("==="), line, col, })
      }
      Some('!') if self.peek_at(1) == Some('=') && self.peek_at(2) == Some('=') => {
        let _ = self.advance()
        let _ = self.advance()
        let _ = self.advance()
        out.push({ kind: Op("!=="), line, col, })
      }
      Some('=') if self.peek_at(1) == Some('=') => {
        let _ = self.advance()
        let _ = self.advance()
        out.push({ kind: Op("=="), line, col, })
      }
      Some('!') if self.peek_at(1) == Some('=') => {
        let _ = self.advance()
        let _ = self.advance()
        out.push({ kind: Op("!="), line, col, })
      }
      Some('<') if self.peek_at(1) == Some('=') => {
        let _ = self.advance()
        let _ = self.advance()
        out.push({ kind: Op("<="), line, col, })
      }
      Some('>') if self.peek_at(1) == Some('=') => {
        let _ = self.advance()
        let _ = self.advance()
        out.push({ kind: Op(">="), line, col, })
      }
      Some('&') if self.peek_at(1) == Some('&') => {
        let _ = self.advance()
        let _ = self.advance()
        out.push({ kind: Op("&&"), line, col, })
      }
      Some('|') if self.peek_at(1) == Some('|') => {
        let _ = self.advance()
        let _ = self.advance()
        out.push({ kind: Op("||"), line, col, })
      }
      Some('+') if self.peek_at(1) == Some('+') => {
        let _ = self.advance()
        let _ = self.advance()
        out.push({ kind: Op("++"), line, col, })
      }
      Some('-') if self.peek_at(1) == Some('-') => {
        let _ = self.advance()
        let _ = self.advance()
        out.push({ kind: Op("--"), line, col, })
      }
      Some('+') if self.peek_at(1) == Some('=') => {
        let _ = self.advance()
        let _ = self.advance()
        out.push({ kind: Op("+="), line, col, })
      }
      Some('-') if self.peek_at(1) == Some('=') => {
        let _ = self.advance()
        let _ = self.advance()
        out.push({ kind: Op("-="), line, col, })
      }
      Some('*') if self.peek_at(1) == Some('=') => {
        let _ = self.advance()
        let _ = self.advance()
        out.push({ kind: Op("*="), line, col, })
      }
      Some('/') if self.peek_at(1) == Some('=') => {
        let _ = self.advance()
        let _ = self.advance()
        out.push({ kind: Op("/="), line, col, })
      }
      Some(op) if op == '+' ||
        op == '-' ||
        op == '*' ||
        op == '/' ||
        op == '%' ||
        op == '=' ||
        op == '!' ||
        op == '<' ||
        op == '>' ||
        op == '|' ||
        op == '&' => {
        let _ = self.advance()
        out.push({ kind: Op(op.to_string()), line, col, })
      }
      Some(other) =>
        raise JsParseError(
          message="Unexpected character '\{other}'",
          line~,
          column=col,
        )
    }
  }
  out
}

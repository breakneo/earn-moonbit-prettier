///|
priv struct JsParser {
  tokens : Array[Tok]
  mut idx : Int32
}

///|
fn JsParser::peek(self : JsParser) -> Tok {
  self.tokens[self.idx]
}

///|
fn count_newlines(s : String) -> Int32 {
  let mut n = 0
  for c in s {
    if c == '\n' {
      n = n + 1
    }
  }
  n
}

///|
fn JsParser::prev_token_end_line(self : JsParser) -> Int32 {
  if self.idx <= 0 {
    return 0
  }
  let t = self.tokens[self.idx - 1]
  match t.kind {
    Template(raw) => t.line + count_newlines(raw)
    Comment(c) =>
      if c.is_line {
        c.line
      } else {
        c.line + count_newlines(c.raw)
      }
    _ => t.line
  }
}

///|
fn JsParser::reject_inline_comment(self : JsParser) -> Unit raise JsParseError {
  match self.peek().kind {
    Comment(_) =>
      raise JsParseError(
        message="Unsupported inline comment position (fail-closed to preserve comments)",
        line=self.peek().line,
        column=self.peek().col,
      )
    _ => ()
  }
}

///|
fn JsParser::ensure_standalone_block_comment(
  self : JsParser,
  tok : Tok,
  c : JsComment,
) -> Unit raise JsParseError {
  if !c.is_line {
    let nxt = self.peek()
    let end_line = c.line + count_newlines(c.raw)
    if nxt.kind != Eof && nxt.kind != RBrace && nxt.line <= end_line {
      raise JsParseError(
        message="Unsupported inline block comment before trailing tokens on same line (fail-closed to preserve comments)",
        line=tok.line,
        column=tok.col,
      )
    }
  }
}

///|
fn JsParser::consume_trailing_comment(
  self : JsParser,
  prev_end_line : Int32,
) -> JsComment? raise JsParseError {
  let tok = self.peek()
  match tok.kind {
    Comment(c) if c.line == prev_end_line => {
      let _ = self.advance()
      self.ensure_standalone_block_comment(tok, c)
      Some(c)
    }
    _ => None
  }
}

///|
fn JsParser::push_stmt_with_trailing(
  self : JsParser,
  out : Array[Stmt],
  stmt : Stmt,
) -> Unit raise JsParseError {
  out.push(stmt)
  match stmt {
    CommentStmt(_) | TrailingCommentStmt(_) => ()
    _ =>
      match self.consume_trailing_comment(self.prev_token_end_line()) {
        Some(c) => out.push(TrailingCommentStmt(c))
        None => ()
      }
  }
}

///|
fn JsParser::advance(self : JsParser) -> Tok {
  let t = self.tokens[self.idx]
  if self.idx + 1 < self.tokens.length() {
    self.idx = self.idx + 1
  }
  t
}

///|
fn JsParser::expect(
  self : JsParser,
  expected : TokKind,
  label : String,
) -> Unit raise JsParseError {
  self.reject_inline_comment()
  let tok = self.peek()
  if tok.kind != expected {
    raise JsParseError(
      message="Expected \{label}",
      line=tok.line,
      column=tok.col,
    )
  }
  let _ = self.advance()
}

///|
fn JsParser::eat_semi(self : JsParser) -> Unit {
  if self.peek().kind == Semi {
    let _ = self.advance()
  }
}

///|
fn JsParser::expect_ident(self : JsParser) -> String raise JsParseError {
  self.reject_inline_comment()
  let tok = self.peek()
  match tok.kind {
    Ident(name) => {
      let _ = self.advance()
      name
    }
    _ =>
      raise JsParseError(
        message="Expected identifier",
        line=tok.line,
        column=tok.col,
      )
  }
}

///|
/// 读取 TypeScript 类型标注（平衡括号/泛型尖括号，遇到分隔符停止）
fn JsParser::parse_type_annotation(
  self : JsParser,
  stop_on_eq : Bool,
) -> String raise JsParseError {
  self.reject_inline_comment()
  let sb = StringBuilder::StringBuilder()
  let mut angle = 0
  let mut paren = 0
  let mut brace = 0
  let mut bracket = 0
  let mut prev_is_word = false
  while true {
    let tok = self.peek()
    let at_top = angle == 0 && paren == 0 && brace == 0 && bracket == 0
    match tok.kind {
      Eof => break
      Semi | Comma | RParen | RBrace if at_top => break
      LBrace if at_top && sb.to_string().length() > 0 => break
      Arrow if at_top => break
      Op("=") if at_top && stop_on_eq => break
      Comment(_) =>
        raise JsParseError(
          message="Unsupported inline comment in type annotation (fail-closed to preserve comments)",
          line=tok.line,
          column=tok.col,
        )
      Ident(w) => {
        let _ = self.advance()
        if prev_is_word {
          sb.write_char(' ')
        }
        sb.write_string(w)
        prev_is_word = true
      }
      Num(n) => {
        let _ = self.advance()
        sb.write_string(n)
        prev_is_word = true
      }
      Str(raw, q) => {
        let _ = self.advance()
        sb.write_char(q)
        sb.write_string(raw)
        sb.write_char(q)
        prev_is_word = false
      }
      Op("<") => {
        let _ = self.advance()
        angle = angle + 1
        sb.write_char('<')
        prev_is_word = false
      }
      Op(">") => {
        let _ = self.advance()
        if angle > 0 {
          angle = angle - 1
        }
        sb.write_char('>')
        prev_is_word = false
      }
      Op("|") => {
        let _ = self.advance()
        sb.write_string(" | ")
        prev_is_word = false
      }
      Op("&") => {
        let _ = self.advance()
        sb.write_string(" & ")
        prev_is_word = false
      }
      LParen => {
        let _ = self.advance()
        paren = paren + 1
        sb.write_char('(')
        prev_is_word = false
      }
      RParen => {
        let _ = self.advance()
        if paren > 0 {
          paren = paren - 1
        }
        sb.write_char(')')
        prev_is_word = false
      }
      LBracket => {
        let _ = self.advance()
        bracket = bracket + 1
        sb.write_char('[')
        prev_is_word = false
      }
      RBracket => {
        let _ = self.advance()
        if bracket > 0 {
          bracket = bracket - 1
        }
        sb.write_char(']')
        prev_is_word = false
      }
      LBrace => {
        let _ = self.advance()
        brace = brace + 1
        sb.write_string("{ ")
        prev_is_word = false
      }
      RBrace => {
        let _ = self.advance()
        if brace > 0 {
          brace = brace - 1
        }
        sb.write_string(" }")
        prev_is_word = false
      }
      Comma => {
        let _ = self.advance()
        sb.write_string(", ")
        prev_is_word = false
      }
      Colon => {
        let _ = self.advance()
        sb.write_string(": ")
        prev_is_word = false
      }
      Dot => {
        let _ = self.advance()
        sb.write_char('.')
        prev_is_word = false
      }
      Question => {
        let _ = self.advance()
        sb.write_char('?')
        prev_is_word = false
      }
      Arrow => {
        let _ = self.advance()
        sb.write_string(" => ")
        prev_is_word = false
      }
      Semi => {
        let _ = self.advance()
        sb.write_string("; ")
        prev_is_word = false
      }
      _ =>
        raise JsParseError(
          message="Unexpected token in TypeScript type annotation",
          line=tok.line,
          column=tok.col,
        )
    }
  }
  sb.to_string()
}

///|

///|
/// 解析变量/参数/循环绑定名或解构模式（支持对象与数组解构）
fn JsParser::parse_binding_pattern(
  self : JsParser,
) -> String raise JsParseError {
  self.reject_inline_comment()
  match self.peek().kind {
    Ident(name) => {
      let _ = self.advance()
      name
    }
    LBrace => {
      let _ = self.advance()
      let items : Array[String] = []
      while true {
        self.reject_inline_comment()
        if self.peek().kind == RBrace {
          let _ = self.advance()
          break
        }
        if self.peek().kind == Spread {
          let _ = self.advance()
          items.push("..." + self.parse_binding_pattern())
        } else {
          let key = self.expect_ident()
          self.reject_inline_comment()
          if self.peek().kind == Colon {
            let _ = self.advance()
            let sub = self.parse_binding_pattern()
            self.reject_inline_comment()
            if self.peek().kind == Op("=") {
              let _ = self.advance()
              let def_doc = expr_to_doc(
                self.parse_expr(),
                JsPrintOptions::default(),
              )
              items.push("\{key}: \{sub} = " + @doc.print_doc(def_doc))
            } else {
              items.push("\{key}: \{sub}")
            }
          } else if self.peek().kind == Op("=") {
            let _ = self.advance()
            let def_doc = expr_to_doc(
              self.parse_expr(),
              JsPrintOptions::default(),
            )
            items.push("\{key} = " + @doc.print_doc(def_doc))
          } else {
            items.push(key)
          }
        }
        self.reject_inline_comment()
        if self.peek().kind == Comma {
          let _ = self.advance()
        } else {
          self.expect(RBrace, "'}'")
          break
        }
      }
      if items.is_empty() {
        "{}"
      } else {
        "{ " + items.join(", ") + " }"
      }
    }
    LBracket => {
      let _ = self.advance()
      let items : Array[String] = []
      while true {
        self.reject_inline_comment()
        if self.peek().kind == RBracket {
          let _ = self.advance()
          break
        }
        if self.peek().kind == Comma {
          let _ = self.advance()
          items.push("")
          continue
        }
        if self.peek().kind == Spread {
          let _ = self.advance()
          items.push("..." + self.parse_binding_pattern())
        } else {
          let sub = self.parse_binding_pattern()
          self.reject_inline_comment()
          if self.peek().kind == Op("=") {
            let _ = self.advance()
            let def_doc = expr_to_doc(
              self.parse_expr(),
              JsPrintOptions::default(),
            )
            items.push("\{sub} = " + @doc.print_doc(def_doc))
          } else {
            items.push(sub)
          }
        }
        self.reject_inline_comment()
        if self.peek().kind == Comma {
          let _ = self.advance()
        } else {
          self.expect(RBracket, "']'")
          break
        }
      }
      "[" + items.join(", ") + "]"
    }
    _ =>
      raise JsParseError(
        message="Expected identifier or destructuring pattern",
        line=self.peek().line,
        column=self.peek().col,
      )
  }
}

///|
fn JsParser::parse_params(self : JsParser) -> Array[Param] raise JsParseError {
  self.expect(LParen, "'('")
  let params : Array[Param] = []
  while true {
    self.reject_inline_comment()
    if self.peek().kind == RParen {
      let _ = self.advance()
      break
    }
    let name = if self.peek().kind == Spread {
      let _ = self.advance()
      "..." + self.parse_binding_pattern()
    } else {
      self.parse_binding_pattern()
    }
    self.reject_inline_comment()
    let mut final_name = name
    if self.peek().kind == Question {
      let _ = self.advance()
      final_name = final_name + "?"
    }
    let type_ann = if self.peek().kind == Colon {
      let _ = self.advance()
      Some(self.parse_type_annotation(true))
    } else {
      None
    }
    self.reject_inline_comment()
    let default_val = if self.peek().kind == Op("=") {
      let _ = self.advance()
      Some(self.parse_expr())
    } else {
      None
    }
    params.push({ name: final_name, type_ann, default_val, })
    self.reject_inline_comment()
    if self.peek().kind == Comma {
      let _ = self.advance()
    } else {
      self.expect(RParen, "')'")
      break
    }
  }
  params
}

///|
fn JsParser::parse_block(self : JsParser) -> Array[Stmt] raise JsParseError {
  self.expect(LBrace, "'{'")
  let stmts : Array[Stmt] = []
  while true {
    match self.peek().kind {
      RBrace => {
        let _ = self.advance()
        break
      }
      Semi => {
        let _ = self.advance()
      }
      Eof =>
        raise JsParseError(
          message="Unclosed '{' block",
          line=self.peek().line,
          column=self.peek().col,
        )
      _ => {
        let stmt = self.parse_stmt()
        self.push_stmt_with_trailing(stmts, stmt)
      }
    }
  }
  stmts
}

///|
fn JsParser::parse_body_or_single(
  self : JsParser,
) -> (Array[Stmt], Bool) raise JsParseError {
  self.reject_inline_comment()
  if self.peek().kind == LBrace {
    (self.parse_block(), true)
  } else {
    ([self.parse_stmt()], false)
  }
}

///|
fn JsParser::is_for_of_or_in_ahead(self : JsParser) -> Bool {
  let mut i = self.idx
  let mut paren = 0
  let mut brace = 0
  let mut bracket = 0
  while i < self.tokens.length() {
    let tok = self.tokens[i]
    let at_top = paren == 0 && brace == 0 && bracket == 0
    match tok.kind {
      Eof => return false
      Semi if at_top => return false
      RParen if at_top => return false
      Ident("of") | Ident("in") if at_top => return true
      LParen => paren = paren + 1
      RParen => if paren > 0 { paren = paren - 1 }
      LBrace => brace = brace + 1
      RBrace => if brace > 0 { brace = brace - 1 }
      LBracket => bracket = bracket + 1
      RBracket => if bracket > 0 { bracket = bracket - 1 }
      _ => ()
    }
    i = i + 1
  }
  false
}

///|
fn JsParser::parse_var_decl_no_semi(self : JsParser) -> Stmt raise JsParseError {
  let kind = match self.advance().kind {
    Ident(k) => k
    _ => "let"
  }
  let name = self.parse_binding_pattern()
  let type_ann = if self.peek().kind == Colon {
    let _ = self.advance()
    Some(self.parse_type_annotation(true))
  } else {
    None
  }
  let init = if self.peek().kind == Op("=") {
    let _ = self.advance()
    Some(self.parse_expr())
  } else {
    None
  }
  VarDecl(kind~, name~, type_ann~, init~)
}

///|
fn JsParser::parse_for_stmt(self : JsParser) -> Stmt raise JsParseError {
  let _ = self.advance() // 'for'
  self.reject_inline_comment()
  let is_await = if self.peek().kind == Ident("await") {
    let _ = self.advance()
    true
  } else {
    false
  }
  self.expect(LParen, "'('")
  self.reject_inline_comment()
  if self.is_for_of_or_in_ahead() {
    let kind = match self.peek().kind {
      Ident("const") | Ident("let") | Ident("var") =>
        match self.advance().kind {
          Ident(k) => k
          _ => ""
        }
      _ => ""
    }
    let var_name = self.parse_binding_pattern()
    self.reject_inline_comment()
    let is_of = match self.peek().kind {
      Ident("of") => {
        let _ = self.advance()
        true
      }
      Ident("in") => {
        let _ = self.advance()
        false
      }
      _ =>
        raise JsParseError(
          message="Expected 'of' or 'in' in for loop",
          line=self.peek().line,
          column=self.peek().col,
        )
    }
    let iterable = self.parse_expr()
    self.expect(RParen, "')'")
    let (body, braced) = self.parse_body_or_single()
    ForOfInStmt(is_await~, kind~, var_name~, is_of~, iterable~, body~, braced~)
  } else {
    let init : Stmt? = if self.peek().kind == Semi {
      None
    } else {
      match self.peek().kind {
        Ident("const") | Ident("let") | Ident("var") =>
          Some(self.parse_var_decl_no_semi())
        _ => Some(ExprStmt(self.parse_expr()))
      }
    }
    self.expect(Semi, "';' in for header")
    self.reject_inline_comment()
    let cond : Expr? = if self.peek().kind == Semi {
      None
    } else {
      Some(self.parse_expr())
    }
    self.expect(Semi, "';' in for header")
    self.reject_inline_comment()
    let update : Expr? = if self.peek().kind == RParen {
      None
    } else {
      Some(self.parse_expr())
    }
    self.expect(RParen, "')'")
    let (body, braced) = self.parse_body_or_single()
    ForStmt(init~, cond~, update~, body~, braced~)
  }
}

///|
fn JsParser::parse_try_stmt(self : JsParser) -> Stmt raise JsParseError {
  let _ = self.advance() // 'try'
  let try_body = self.parse_block()
  let mut catch_param : String? = None
  let mut catch_body : Array[Stmt]? = None
  if self.peek().kind == Ident("catch") {
    let _ = self.advance()
    self.reject_inline_comment()
    if self.peek().kind == LParen {
      let _ = self.advance()
      catch_param = Some(self.parse_binding_pattern())
      self.expect(RParen, "')'")
    }
    catch_body = Some(self.parse_block())
  }
  let finally_body : Array[Stmt]? = if self.peek().kind == Ident("finally") {
    let _ = self.advance()
    Some(self.parse_block())
  } else {
    None
  }
  TryStmt(try_body~, catch_param~, catch_body~, finally_body~)
}

///|
fn JsParser::parse_switch_stmt(self : JsParser) -> Stmt raise JsParseError {
  let _ = self.advance() // 'switch'
  self.expect(LParen, "'('")
  let discriminant = self.parse_expr()
  self.expect(RParen, "')'")
  self.expect(LBrace, "'{'")
  let cases : Array[SwitchCase] = []
  while true {
    self.reject_inline_comment()
    match self.peek().kind {
      RBrace => {
        let _ = self.advance()
        break
      }
      Ident("case") => {
        let _ = self.advance()
        let test_expr = Some(self.parse_expr())
        self.expect(Colon, "':' after case expression")
        let body : Array[Stmt] = []
        while true {
          match self.peek().kind {
            RBrace | Eof | Ident("case") | Ident("default") => break
            Semi => {
              let _ = self.advance()
            }
            _ => {
              let stmt = self.parse_stmt()
              self.push_stmt_with_trailing(body, stmt)
            }
          }
        }
        cases.push({ test_expr, body, })
      }
      Ident("default") => {
        let _ = self.advance()
        self.expect(Colon, "':' after default")
        let body : Array[Stmt] = []
        while true {
          match self.peek().kind {
            RBrace | Eof | Ident("case") | Ident("default") => break
            Semi => {
              let _ = self.advance()
            }
            _ => {
              let stmt = self.parse_stmt()
              self.push_stmt_with_trailing(body, stmt)
            }
          }
        }
        cases.push({ test_expr: None, body, })
      }
      _ =>
        raise JsParseError(
          message="Expected 'case', 'default' or '}' in switch",
          line=self.peek().line,
          column=self.peek().col,
        )
    }
  }
  SwitchStmt(discriminant~, cases~)
}

///|
/// 前瞻判断当前 `(` 或 `async (` 或 `ident =>` 是否为箭头函数
fn JsParser::is_arrow_fn_ahead(self : JsParser) -> Bool {
  let saved = self.idx
  let mut i = saved
  if self.tokens[i].kind == Ident("async") {
    i = i + 1
  }
  if i >= self.tokens.length() {
    return false
  }
  match self.tokens[i].kind {
    Ident(_) =>
      if i + 1 < self.tokens.length() && self.tokens[i + 1].kind == Arrow {
        true
      } else {
        false
      }
    LParen => {
      let mut depth = 0
      while i < self.tokens.length() {
        match self.tokens[i].kind {
          LParen => depth = depth + 1
          RParen => {
            depth = depth - 1
            if depth == 0 {
              i = i + 1
              break
            }
          }
          Eof => return false
          _ => ()
        }
        i = i + 1
      }
      // 跳过可选返回类型 `: ReturnType`
      if i < self.tokens.length() && self.tokens[i].kind == Colon {
        i = i + 1
        let mut angle = 0
        while i < self.tokens.length() {
          match self.tokens[i].kind {
            Arrow if angle == 0 => return true
            Op("<") => angle = angle + 1
            Op(">") => if angle > 0 { angle = angle - 1 }
            Semi | LBrace | Eof => return false
            _ => ()
          }
          i = i + 1
        }
        false
      } else {
        i < self.tokens.length() && self.tokens[i].kind == Arrow
      }
    }
    _ => false
  }
}

///|
fn JsParser::parse_arrow_fn(self : JsParser) -> Expr raise JsParseError {
  self.reject_inline_comment()
  let is_async = if self.peek().kind == Ident("async") {
    let _ = self.advance()
    true
  } else {
    false
  }
  let params = match self.peek().kind {
    LParen => self.parse_params()
    Ident(name) => {
      let _ = self.advance()
      [{ name, type_ann: None, default_val: None, }]
    }
    _ =>
      raise JsParseError(
        message="Expected arrow function parameters",
        line=self.peek().line,
        column=self.peek().col,
      )
  }
  let return_type = if self.peek().kind == Colon {
    let _ = self.advance()
    Some(self.parse_type_annotation(false))
  } else {
    None
  }
  self.expect(Arrow, "'=>'")
  self.reject_inline_comment()
  if self.peek().kind == LBrace {
    let body = self.parse_block()
    ArrowFn(
      is_async~,
      params~,
      return_type~,
      body_expr=None,
      body_stmts=Some(body),
    )
  } else {
    let body = self.parse_expr()
    ArrowFn(
      is_async~,
      params~,
      return_type~,
      body_expr=Some(body),
      body_stmts=None,
    )
  }
}

///|
fn JsParser::parse_args(self : JsParser) -> Array[Expr] raise JsParseError {
  self.expect(LParen, "'('")
  let args : Array[Expr] = []
  while true {
    self.reject_inline_comment()
    if self.peek().kind == RParen {
      let _ = self.advance()
      break
    }
    if self.peek().kind == Spread {
      let _ = self.advance()
      args.push(SpreadExpr(self.parse_expr()))
    } else {
      args.push(self.parse_expr())
    }
    self.reject_inline_comment()
    if self.peek().kind == Comma {
      let _ = self.advance()
    } else {
      self.expect(RParen, "')'")
      break
    }
  }
  args
}

///|
fn JsParser::parse_primary(self : JsParser) -> Expr raise JsParseError {
  self.reject_inline_comment()
  if self.is_arrow_fn_ahead() {
    return self.parse_arrow_fn()
  }
  let tok = self.peek()
  match tok.kind {
    Ident("true") => {
      let _ = self.advance()
      BoolLit(true)
    }
    Ident("false") => {
      let _ = self.advance()
      BoolLit(false)
    }
    Ident("null") => {
      let _ = self.advance()
      NullLit
    }
    Ident("new") => {
      let _ = self.advance()
      let callee = self.parse_member_only()
      let args = if self.peek().kind == LParen { self.parse_args() } else { [] }
      NewExpr(callee~, args~)
    }
    Ident(name) => {
      let _ = self.advance()
      Ident(name)
    }
    Num(raw) => {
      let _ = self.advance()
      NumberLit(raw)
    }
    Str(raw, q) => {
      let _ = self.advance()
      StringLit(raw~, quote=q)
    }
    Template(raw) => {
      let _ = self.advance()
      TemplateLit(raw)
    }
    LParen => {
      let _ = self.advance()
      let inner = self.parse_expr()
      self.expect(RParen, "')'")
      Paren(inner)
    }
    LBracket => {
      let _ = self.advance()
      let items : Array[Expr] = []
      while true {
        self.reject_inline_comment()
        if self.peek().kind == RBracket {
          let _ = self.advance()
          break
        }
        if self.peek().kind == Spread {
          let _ = self.advance()
          items.push(SpreadExpr(self.parse_expr()))
        } else {
          items.push(self.parse_expr())
        }
        self.reject_inline_comment()
        if self.peek().kind == Comma {
          let _ = self.advance()
        } else {
          self.expect(RBracket, "']'")
          break
        }
      }
      ArrayLit(items)
    }
    LBrace => {
      let _ = self.advance()
      let props : Array[ObjectProp] = []
      while true {
        self.reject_inline_comment()
        if self.peek().kind == RBrace {
          let _ = self.advance()
          break
        }
        if self.peek().kind == Spread {
          let _ = self.advance()
          props.push(Spread(self.parse_expr()))
        } else {
          let ktok = self.peek()
          let (key_str, is_ident) = match ktok.kind {
            Ident(id) => {
              let _ = self.advance()
              (id, true)
            }
            Str(raw, q) => {
              let _ = self.advance()
              (q.to_string() + raw + q.to_string(), false)
            }
            Num(n) => {
              let _ = self.advance()
              (n, false)
            }
            _ =>
              raise JsParseError(
                message="Expected object property key",
                line=ktok.line,
                column=ktok.col,
              )
          }
          self.reject_inline_comment()
          if self.peek().kind == Colon {
            let _ = self.advance()
            let val = self.parse_expr()
            props.push(KeyValue(key=key_str, value=val, shorthand=false))
          } else if is_ident {
            props.push(
              KeyValue(key=key_str, value=Ident(key_str), shorthand=true),
            )
          } else {
            raise JsParseError(
              message="Expected ':' after object key",
              line=self.peek().line,
              column=self.peek().col,
            )
          }
        }
        self.reject_inline_comment()
        if self.peek().kind == Comma {
          let _ = self.advance()
        } else {
          self.expect(RBrace, "'}'")
          break
        }
      }
      ObjectLit(props)
    }
    _ =>
      raise JsParseError(
        message="Unexpected token in expression",
        line=tok.line,
        column=tok.col,
      )
  }
}

///|
fn JsParser::parse_member_only(self : JsParser) -> Expr raise JsParseError {
  let mut expr = self.parse_primary()
  while true {
    match self.peek().kind {
      Dot => {
        let _ = self.advance()
        let prop = self.expect_ident()
        expr = Member(object=expr, property=prop, optional=false)
      }
      OptChain => {
        let _ = self.advance()
        let prop = self.expect_ident()
        expr = Member(object=expr, property=prop, optional=true)
      }
      _ => break
    }
  }
  expr
}

///|
fn JsParser::parse_postfix(self : JsParser) -> Expr raise JsParseError {
  let mut expr = self.parse_primary()
  while true {
    match self.peek().kind {
      Dot => {
        let _ = self.advance()
        let prop = self.expect_ident()
        expr = Member(object=expr, property=prop, optional=false)
      }
      OptChain => {
        let _ = self.advance()
        let prop = self.expect_ident()
        expr = Member(object=expr, property=prop, optional=true)
      }
      LBracket => {
        let _ = self.advance()
        let index = self.parse_expr()
        self.expect(RBracket, "']'")
        expr = Index(object=expr, index~)
      }
      LParen => {
        let args = self.parse_args()
        expr = Call(callee=expr, args~)
      }
      Op("++") | Op("--") => {
        let op = match self.advance().kind {
          Op(s) => s
          _ => "++"
        }
        expr = Update(op~, arg=expr, prefix=false)
      }
      _ => break
    }
  }
  expr
}

///|
fn JsParser::parse_unary(self : JsParser) -> Expr raise JsParseError {
  self.reject_inline_comment()
  match self.peek().kind {
    Op("++") | Op("--") => {
      let op = match self.advance().kind {
        Op(s) => s
        _ => "++"
      }
      Update(op~, arg=self.parse_unary(), prefix=true)
    }
    Op("!") | Op("-") | Op("+") => {
      let op = match self.advance().kind {
        Op(s) => s
        _ => "!"
      }
      Unary(op~, arg=self.parse_unary())
    }
    Ident("typeof") | Ident("await") => {
      let op = match self.advance().kind {
        Ident(s) => s
        _ => "typeof"
      }
      Unary(op~, arg=self.parse_unary())
    }
    _ => self.parse_postfix()
  }
}

///|
fn binary_prec(op : String) -> Int32 {
  match op {
    "??" => 2
    "||" => 3
    "&&" => 4
    "==" | "!=" | "===" | "!==" => 5
    "<" | "<=" | ">" | ">=" => 6
    "+" | "-" => 7
    "*" | "/" | "%" => 8
    _ => 0
  }
}

///|
fn JsParser::parse_binary(
  self : JsParser,
  min_prec : Int32,
) -> Expr raise JsParseError {
  let mut left = self.parse_unary()
  while true {
    match self.peek().kind {
      Op(op) => {
        let prec = binary_prec(op)
        if prec < min_prec || prec == 0 {
          break
        }
        let _ = self.advance()
        let right = self.parse_binary(prec + 1)
        left = Binary(op~, left~, right~)
      }
      _ => break
    }
  }
  left
}

///|
fn JsParser::parse_expr(self : JsParser) -> Expr raise JsParseError {
  let cond = self.parse_binary(1)
  match self.peek().kind {
    Question => {
      let _ = self.advance()
      let then_expr = self.parse_expr()
      self.expect(Colon, "':' in ternary expression")
      let else_expr = self.parse_expr()
      Ternary(cond~, then_expr~, else_expr~)
    }
    Op("=") | Op("+=") | Op("-=") | Op("*=") | Op("/=") => {
      let op = match self.advance().kind {
        Op(s) => s
        _ => "="
      }
      let right = self.parse_expr()
      Assign(op~, left=cond, right~)
    }
    _ => cond
  }
}

///|
fn JsParser::parse_import(self : JsParser) -> Stmt raise JsParseError {
  let _ = self.advance() // 'import'
  let mut default_name : String? = None
  let mut namespace_name : String? = None
  let named : Array[String] = []
  self.reject_inline_comment()
  match self.peek().kind {
    Ident(name) => {
      let _ = self.advance()
      default_name = Some(name)
      self.reject_inline_comment()
      if self.peek().kind == Comma {
        let _ = self.advance()
      }
    }
    _ => ()
  }
  self.reject_inline_comment()
  if self.peek().kind == Op("*") {
    let _ = self.advance()
    let _ = self.expect_ident() // 'as'
    namespace_name = Some(self.expect_ident())
  } else if self.peek().kind == LBrace {
    let _ = self.advance()
    while true {
      self.reject_inline_comment()
      if self.peek().kind == RBrace {
        let _ = self.advance()
        break
      }
      let first = self.expect_ident()
      self.reject_inline_comment()
      if self.peek().kind == Ident("as") {
        let _ = self.advance()
        let alias_name = self.expect_ident()
        named.push("\{first} as \{alias_name}")
      } else {
        named.push(first)
      }
      self.reject_inline_comment()
      if self.peek().kind == Comma {
        let _ = self.advance()
      } else {
        self.expect(RBrace, "'}'")
        break
      }
    }
  }
  self.reject_inline_comment()
  if self.peek().kind == Ident("from") {
    let _ = self.advance()
  }
  self.reject_inline_comment()
  let src_tok = self.peek()
  let (source_raw, source_quote) = match src_tok.kind {
    Str(raw, q) => {
      let _ = self.advance()
      (raw, q)
    }
    _ =>
      raise JsParseError(
        message="Expected module specifier string",
        line=src_tok.line,
        column=src_tok.col,
      )
  }
  self.eat_semi()
  ImportStmt(default_name~, namespace_name~, named~, source_raw~, source_quote~)
}

///|
fn JsParser::parse_interface(self : JsParser) -> Stmt raise JsParseError {
  let _ = self.advance() // 'interface'
  let name = self.expect_ident()
  self.expect(LBrace, "'{'")
  let fields : Array[InterfaceField] = []
  while true {
    self.reject_inline_comment()
    if self.peek().kind == RBrace {
      let _ = self.advance()
      break
    }
    let fname = self.expect_ident()
    let optional = if self.peek().kind == Question {
      let _ = self.advance()
      true
    } else {
      false
    }
    self.expect(Colon, "':'")
    let type_ann = self.parse_type_annotation(false)
    if self.peek().kind == Semi || self.peek().kind == Comma {
      let _ = self.advance()
    }
    fields.push({ name: fname, optional, type_ann, })
  }
  InterfaceDecl(name~, fields~)
}

///|
fn JsParser::parse_class_decl(self : JsParser) -> Stmt raise JsParseError {
  let _ = self.advance() // 'class'
  let name = self.expect_ident()
  self.reject_inline_comment()
  let super_name = if self.peek().kind == Ident("extends") {
    let _ = self.advance()
    let sup_expr = self.parse_member_only()
    Some(@doc.print_doc(expr_to_doc(sup_expr, JsPrintOptions::default())))
  } else {
    None
  }
  self.expect(LBrace, "'{'")
  let members : Array[ClassMember] = []
  while true {
    match self.peek().kind {
      Comment(c) => {
        let tok = self.advance()
        self.ensure_standalone_block_comment(tok, c)
        members.push(CommentMember(c))
        continue
      }
      RBrace => {
        let _ = self.advance()
        break
      }
      Semi => {
        let _ = self.advance()
        continue
      }
      Eof =>
        raise JsParseError(
          message="Unclosed class '{' block",
          line=self.peek().line,
          column=self.peek().col,
        )
      _ => ()
    }
    let mut is_static = false
    let mut is_async = false
    let mut kind = ""
    if self.peek().kind == Ident("static") &&
      self.idx + 1 < self.tokens.length() {
      let nxt = self.tokens[self.idx + 1].kind
      if nxt != LParen && nxt != Op("=") && nxt != Colon && nxt != Semi {
        let _ = self.advance()
        is_static = true
        self.reject_inline_comment()
      }
    }
    if self.peek().kind == Ident("async") && self.idx + 1 < self.tokens.length() {
      let nxt = self.tokens[self.idx + 1].kind
      if nxt != LParen && nxt != Op("=") && nxt != Colon && nxt != Semi {
        let _ = self.advance()
        is_async = true
        self.reject_inline_comment()
      }
    }
    match self.peek().kind {
      Ident("get") | Ident("set") if self.idx + 1 < self.tokens.length() => {
        let nxt = self.tokens[self.idx + 1].kind
        if nxt != LParen && nxt != Op("=") && nxt != Colon && nxt != Semi {
          kind = match self.advance().kind {
            Ident(k) => k
            _ => ""
          }
          self.reject_inline_comment()
        }
      }
      _ => ()
    }
    let mname = self.expect_ident()
    self.reject_inline_comment()
    if self.peek().kind == LParen {
      let params = self.parse_params()
      let return_type = if self.peek().kind == Colon {
        let _ = self.advance()
        Some(self.parse_type_annotation(false))
      } else {
        None
      }
      let body = self.parse_block()
      members.push(
        Method(
          is_async~,
          is_static~,
          kind~,
          name=mname,
          params~,
          return_type~,
          body~,
        ),
      )
    } else {
      let type_ann = if self.peek().kind == Colon {
        let _ = self.advance()
        Some(self.parse_type_annotation(true))
      } else {
        None
      }
      let init = if self.peek().kind == Op("=") {
        let _ = self.advance()
        Some(self.parse_expr())
      } else {
        None
      }
      self.eat_semi()
      members.push(Field(is_static~, name=mname, type_ann~, init~))
    }
    let member_end_line = self.prev_token_end_line()
    match self.peek().kind {
      Comment(c) if c.line == member_end_line =>
        raise JsParseError(
          message="Unsupported trailing comment on class member line (fail-closed to preserve comments)",
          line=self.peek().line,
          column=self.peek().col,
        )
      _ => ()
    }
  }
  ClassDecl(name~, super_name~, members~)
}

///|
fn JsParser::parse_stmt(self : JsParser) -> Stmt raise JsParseError {
  match self.peek().kind {
    Comment(c) => {
      let tok = self.advance()
      self.ensure_standalone_block_comment(tok, c)
      CommentStmt(c)
    }
    Ident("import") => self.parse_import()
    Ident("export") => {
      let _ = self.advance()
      self.reject_inline_comment()
      if self.peek().kind == Ident("default") {
        let _ = self.advance()
        let expr = self.parse_expr()
        self.eat_semi()
        ExportDefault(expr)
      } else {
        ExportNamed(self.parse_stmt())
      }
    }
    Ident("type") => {
      let _ = self.advance()
      let name = self.expect_ident()
      self.expect(Op("="), "'='")
      let value = self.parse_type_annotation(false)
      self.eat_semi()
      TypeAlias(name~, value~)
    }
    Ident("interface") => self.parse_interface()
    Ident("class") => self.parse_class_decl()
    Ident("const") | Ident("let") | Ident("var") => {
      let kind = match self.advance().kind {
        Ident(k) => k
        _ => "const"
      }
      let name = self.parse_binding_pattern()
      let type_ann = if self.peek().kind == Colon {
        let _ = self.advance()
        Some(self.parse_type_annotation(true))
      } else {
        None
      }
      let init = if self.peek().kind == Op("=") {
        let _ = self.advance()
        Some(self.parse_expr())
      } else {
        None
      }
      self.eat_semi()
      VarDecl(kind~, name~, type_ann~, init~)
    }
    Ident("async") if self.idx + 1 < self.tokens.length() &&
      self.tokens[self.idx + 1].kind == Ident("function") => {
      let _ = self.advance()
      let _ = self.advance()
      let name = self.expect_ident()
      let params = self.parse_params()
      let return_type = if self.peek().kind == Colon {
        let _ = self.advance()
        Some(self.parse_type_annotation(false))
      } else {
        None
      }
      let body = self.parse_block()
      FuncDecl(is_async=true, name~, params~, return_type~, body~)
    }
    Ident("function") => {
      let _ = self.advance()
      let name = self.expect_ident()
      let params = self.parse_params()
      let return_type = if self.peek().kind == Colon {
        let _ = self.advance()
        Some(self.parse_type_annotation(false))
      } else {
        None
      }
      let body = self.parse_block()
      FuncDecl(is_async=false, name~, params~, return_type~, body~)
    }
    Ident("if") => {
      let _ = self.advance()
      self.expect(LParen, "'('")
      let cond = self.parse_expr()
      self.expect(RParen, "')'")
      let (then_body, then_braced) = self.parse_body_or_single()
      if self.peek().kind == Ident("else") {
        let _ = self.advance()
        self.reject_inline_comment()
        if self.peek().kind == Ident("if") {
          IfStmt(
            cond~,
            then_body~,
            then_braced~,
            else_if=Some(self.parse_stmt()),
            else_body=None,
            else_braced=false,
          )
        } else {
          let (eb, ebraced) = self.parse_body_or_single()
          IfStmt(
            cond~,
            then_body~,
            then_braced~,
            else_if=None,
            else_body=Some(eb),
            else_braced=ebraced,
          )
        }
      } else {
        IfStmt(
          cond~,
          then_body~,
          then_braced~,
          else_if=None,
          else_body=None,
          else_braced=false,
        )
      }
    }
    Ident("while") => {
      let _ = self.advance()
      self.expect(LParen, "'('")
      let cond = self.parse_expr()
      self.expect(RParen, "')'")
      let (body, braced) = self.parse_body_or_single()
      WhileStmt(cond~, body~, braced~)
    }
    Ident("for") => self.parse_for_stmt()
    Ident("try") => self.parse_try_stmt()
    Ident("switch") => self.parse_switch_stmt()
    Ident("break") => {
      let _ = self.advance()
      self.eat_semi()
      BreakStmt
    }
    Ident("continue") => {
      let _ = self.advance()
      self.eat_semi()
      ContinueStmt
    }
    Ident("return") => {
      let _ = self.advance()
      match self.peek().kind {
        Semi | RBrace | Eof => {
          self.eat_semi()
          ReturnStmt(None)
        }
        _ => {
          let e = self.parse_expr()
          self.eat_semi()
          ReturnStmt(Some(e))
        }
      }
    }
    Ident("throw") => {
      let _ = self.advance()
      let e = self.parse_expr()
      self.eat_semi()
      ThrowStmt(e)
    }
    _ => {
      let e = self.parse_expr()
      self.eat_semi()
      ExprStmt(e)
    }
  }
}

///|
/// 解析 JS / TS 源码为 Program AST
pub fn parse_js(source : String) -> Program raise JsParseError {
  let lexer = JsLexer::new(source)
  let tokens = lexer.tokenize()
  let parser : JsParser = { tokens, idx: 0, }
  let stmts : Array[Stmt] = []
  while parser.peek().kind != Eof {
    if parser.peek().kind == Semi {
      let _ = parser.advance()
      continue
    }
    let stmt = parser.parse_stmt()
    parser.push_stmt_with_trailing(stmts, stmt)
  }
  { stmts, }
}

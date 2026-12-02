///|
/// JS / TS 尾随逗号模式
#derive(Debug, Eq)
pub(all) enum JsTrailingComma {
  None
  Es5
  All
}

///|
/// JS / TS 打印配置（默认值与 Prettier 3.x 一致）
#derive(Debug, Eq)
pub(all) struct JsPrintOptions {
  print_width : Int32
  tab_width : Int32
  use_tabs : Bool
  semi : Bool
  single_quote : Bool
  trailing_comma : JsTrailingComma
  bracket_spacing : Bool
  insert_final_newline : Bool
}

///|
pub fn JsPrintOptions::default() -> JsPrintOptions {
  {
    print_width: 80,
    tab_width: 2,
    use_tabs: false,
    semi: true,
    single_quote: false,
    trailing_comma: Es5,
    bracket_spacing: true,
    insert_final_newline: true,
  }
}

///|
/// 对齐 Prettier 最小转义引号选择策略
fn format_string_literal(
  raw : String,
  orig_quote : Char,
  single_quote : Bool,
) -> String {
  let preferred = if single_quote { '\'' } else { '"' }
  let alternate = if single_quote { '"' } else { '\'' }
  if orig_quote == preferred {
    return preferred.to_string() + raw + preferred.to_string()
  }
  // 统计未转义的目标引号数量，若有目标引号则保留原引号避免额外转义
  let chars = raw.iter().collect()
  let mut pref_count = 0
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '\\' && i + 1 < chars.length() {
      i = i + 2
      continue
    }
    if chars[i] == preferred {
      pref_count = pref_count + 1
    }
    i = i + 1
  }
  if pref_count > 0 {
    return alternate.to_string() + raw + alternate.to_string()
  }
  // 去掉原引号多余的反斜杠转义（如 `\'` -> `'` 当切到双引号时）
  let sb = StringBuilder::StringBuilder()
  sb.write_char(preferred)
  let mut j = 0
  while j < chars.length() {
    if chars[j] == '\\' && j + 1 < chars.length() && chars[j + 1] == alternate {
      sb.write_char(alternate)
      j = j + 2
      continue
    }
    sb.write_char(chars[j])
    j = j + 1
  }
  sb.write_char(preferred)
  sb.to_string()
}

///|
fn semi_doc(opts : JsPrintOptions) -> @doc.Doc {
  if opts.semi {
    @doc.text(";")
  } else {
    @doc.empty()
  }
}

///|
fn split_binding_elements(inner : String) -> Array[String] {
  let chars = inner.iter().collect()
  let out : Array[String] = []
  let sb = StringBuilder::StringBuilder()
  let mut brace = 0
  let mut bracket = 0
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
        if c == '"' || c == '\'' || c == '`' {
          quote = Some(c)
          sb.write_char(c)
        } else if c == '{' {
          brace = brace + 1
          sb.write_char(c)
        } else if c == '}' {
          if brace > 0 {
            brace = brace - 1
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
        } else if c == '(' {
          paren = paren + 1
          sb.write_char(c)
        } else if c == ')' {
          if paren > 0 {
            paren = paren - 1
          }
          sb.write_char(c)
        } else if c == ',' && brace == 0 && bracket == 0 && paren == 0 {
          out.push(sb.to_string().trim().to_owned())
          sb.reset()
        } else {
          sb.write_char(c)
        }
    }
    i = i + 1
  }
  out.push(sb.to_string().trim().to_owned())
  out
}

///|
fn binding_to_doc(name : String, opts : JsPrintOptions) -> @doc.Doc {
  let trimmed = name.trim().to_owned()
  if trimmed.has_prefix("{") && trimmed.has_suffix("}") {
    let chars = trimmed.iter().collect()
    let inner = String::from_array(chars[1:chars.length() - 1])
      .trim()
      .to_owned()
    if inner.is_empty() {
      return @doc.text("{}")
    }
    let items = split_binding_elements(inner)
    let mut has_nested = false
    let item_docs : Array[@doc.Doc] = []
    for item in items {
      if item.contains_char('{') || item.contains_char('[') {
        has_nested = true
      }
      item_docs.push(@doc.text(item))
    }
    let edge = if opts.bracket_spacing { @doc.line() } else { @doc.softline() }
    let trailing = match opts.trailing_comma {
      None => @doc.empty()
      Es5 | All => @doc.if_break(@doc.text(","))
    }
    return @doc.group(
      @doc.concat([
        @doc.text("{"),
        @doc.indent(
          @doc.concat([
            edge,
            @doc.join(@doc.concat([@doc.text(","), @doc.line()]), item_docs),
            trailing,
          ]),
        ),
        edge,
        @doc.text("}"),
      ]),
      should_break=has_nested,
    )
  }
  @doc.text(trimmed)
}

///|
fn param_to_doc(p : Param, opts : JsPrintOptions) -> @doc.Doc {
  let parts : Array[@doc.Doc] = [binding_to_doc(p.name, opts)]
  match p.type_ann {
    Some(t) => {
      parts.push(@doc.text(": "))
      parts.push(@doc.text(t))
    }
    None => ()
  }
  match p.default_val {
    Some(e) => {
      parts.push(@doc.text(" = "))
      parts.push(expr_to_doc(e, opts))
    }
    None => ()
  }
  @doc.concat(parts)
}

///|
fn params_to_doc(params : Array[Param], opts : JsPrintOptions) -> @doc.Doc {
  if params.is_empty() {
    return @doc.text("()")
  }
  let items : Array[@doc.Doc] = []
  for p in params {
    items.push(param_to_doc(p, opts))
  }
  let trailing = match opts.trailing_comma {
    All => @doc.if_break(@doc.text(","))
    Es5 | None => @doc.empty()
  }
  @doc.group(
    @doc.concat([
      @doc.text("("),
      @doc.indent(
        @doc.concat([
          @doc.softline(),
          @doc.join(@doc.concat([@doc.text(","), @doc.line()]), items),
          trailing,
        ]),
      ),
      @doc.softline(),
      @doc.text(")"),
    ]),
  )
}

///|
fn render_stmt_list(stmts : Array[Stmt], opts : JsPrintOptions) -> @doc.Doc {
  let parts : Array[@doc.Doc] = []
  for i = 0; i < stmts.length(); i = i + 1 {
    match stmts[i] {
      TrailingCommentStmt(c) =>
        if i > 0 {
          parts.push(@doc.text(" " + c.raw))
        } else {
          parts.push(@doc.text(c.raw))
        }
      stmt => {
        if i > 0 {
          parts.push(@doc.hardline())
        }
        parts.push(stmt_to_doc(stmt, opts))
      }
    }
  }
  @doc.concat(parts)
}

///|
fn block_to_doc(stmts : Array[Stmt], opts : JsPrintOptions) -> @doc.Doc {
  if stmts.is_empty() {
    return @doc.text("{}")
  }
  @doc.concat([
    @doc.text("{"),
    @doc.indent(@doc.concat([@doc.hardline(), render_stmt_list(stmts, opts)])),
    @doc.hardline(),
    @doc.text("}"),
  ])
}

///|
fn expr_to_doc(expr : Expr, opts : JsPrintOptions) -> @doc.Doc {
  match expr {
    Ident(name) => @doc.text(name)
    NumberLit(raw) => @doc.text(raw)
    StringLit(raw~, quote~) =>
      @doc.text(format_string_literal(raw, quote, opts.single_quote))
    TemplateLit(raw) => @doc.text(raw)
    BoolLit(true) => @doc.text("true")
    BoolLit(false) => @doc.text("false")
    NullLit => @doc.text("null")
    SpreadExpr(inner) =>
      @doc.concat([@doc.text("..."), expr_to_doc(inner, opts)])
    Paren(inner) =>
      @doc.group(
        @doc.concat([
          @doc.text("("),
          @doc.indent(@doc.concat([@doc.softline(), expr_to_doc(inner, opts)])),
          @doc.softline(),
          @doc.text(")"),
        ]),
      )
    ArrayLit(items) => {
      if items.is_empty() {
        return @doc.text("[]")
      }
      let docs : Array[@doc.Doc] = []
      for item in items {
        docs.push(expr_to_doc(item, opts))
      }
      let trailing = match opts.trailing_comma {
        None => @doc.empty()
        Es5 | All => @doc.if_break(@doc.text(","))
      }
      @doc.group(
        @doc.concat([
          @doc.text("["),
          @doc.indent(
            @doc.concat([
              @doc.softline(),
              @doc.join(@doc.concat([@doc.text(","), @doc.line()]), docs),
              trailing,
            ]),
          ),
          @doc.softline(),
          @doc.text("]"),
        ]),
      )
    }
    ObjectLit(props) => {
      if props.is_empty() {
        return @doc.text("{}")
      }
      let docs : Array[@doc.Doc] = []
      for prop in props {
        match prop {
          Spread(e) =>
            docs.push(@doc.concat([@doc.text("..."), expr_to_doc(e, opts)]))
          KeyValue(key~, value~, shorthand~) =>
            if shorthand {
              docs.push(@doc.text(key))
            } else {
              docs.push(
                @doc.concat([
                  @doc.text(key),
                  @doc.text(": "),
                  expr_to_doc(value, opts),
                ]),
              )
            }
        }
      }
      let trailing = match opts.trailing_comma {
        None => @doc.empty()
        Es5 | All => @doc.if_break(@doc.text(","))
      }
      let inner_edge = if opts.bracket_spacing {
        @doc.line()
      } else {
        @doc.softline()
      }
      @doc.group(
        @doc.concat([
          @doc.text("{"),
          @doc.indent(
            @doc.concat([
              inner_edge,
              @doc.join(@doc.concat([@doc.text(","), @doc.line()]), docs),
              trailing,
            ]),
          ),
          inner_edge,
          @doc.text("}"),
        ]),
      )
    }
    Unary(op~, arg~) =>
      if op == "typeof" || op == "await" {
        @doc.concat([@doc.text(op), @doc.text(" "), expr_to_doc(arg, opts)])
      } else {
        @doc.concat([@doc.text(op), expr_to_doc(arg, opts)])
      }
    Update(op~, arg~, prefix~) =>
      if prefix {
        @doc.concat([@doc.text(op), expr_to_doc(arg, opts)])
      } else {
        @doc.concat([expr_to_doc(arg, opts), @doc.text(op)])
      }
    Binary(op~, left~, right~) =>
      @doc.group(
        @doc.concat([
          expr_to_doc(left, opts),
          @doc.text(" "),
          @doc.text(op),
          @doc.indent(@doc.concat([@doc.line(), expr_to_doc(right, opts)])),
        ]),
      )
    Assign(op~, left~, right~) =>
      @doc.group(
        @doc.concat([
          expr_to_doc(left, opts),
          @doc.text(" \{op} "),
          expr_to_doc(right, opts),
        ]),
      )
    Ternary(cond~, then_expr~, else_expr~) =>
      @doc.group(
        @doc.concat([
          expr_to_doc(cond, opts),
          @doc.indent(
            @doc.concat([
              @doc.line(),
              @doc.text("? "),
              expr_to_doc(then_expr, opts),
              @doc.line(),
              @doc.text(": "),
              expr_to_doc(else_expr, opts),
            ]),
          ),
        ]),
      )
    Member(object~, property~, optional~) => {
      let sep = if optional { "?." } else { "." }
      @doc.concat([
        expr_to_doc(object, opts),
        @doc.text(sep),
        @doc.text(property),
      ])
    }
    Index(object~, index~) =>
      @doc.concat([
        expr_to_doc(object, opts),
        @doc.text("["),
        expr_to_doc(index, opts),
        @doc.text("]"),
      ])
    Call(callee~, args~) => {
      let arg_docs : Array[@doc.Doc] = []
      for a in args {
        arg_docs.push(expr_to_doc(a, opts))
      }
      if arg_docs.is_empty() {
        return @doc.concat([expr_to_doc(callee, opts), @doc.text("()")])
      }
      let trailing = match opts.trailing_comma {
        All => @doc.if_break(@doc.text(","))
        Es5 | None => @doc.empty()
      }
      @doc.concat([
        expr_to_doc(callee, opts),
        @doc.group(
          @doc.concat([
            @doc.text("("),
            @doc.indent(
              @doc.concat([
                @doc.softline(),
                @doc.join(@doc.concat([@doc.text(","), @doc.line()]), arg_docs),
                trailing,
              ]),
            ),
            @doc.softline(),
            @doc.text(")"),
          ]),
        ),
      ])
    }
    NewExpr(callee~, args~) => {
      let arg_docs : Array[@doc.Doc] = []
      for a in args {
        arg_docs.push(expr_to_doc(a, opts))
      }
      @doc.concat([
        @doc.text("new "),
        expr_to_doc(callee, opts),
        @doc.text("("),
        @doc.join(@doc.text(", "), arg_docs),
        @doc.text(")"),
      ])
    }
    ArrowFn(is_async~, params~, return_type~, body_expr~, body_stmts~) => {
      let head : Array[@doc.Doc] = []
      if is_async {
        head.push(@doc.text("async "))
      }
      head.push(params_to_doc(params, opts))
      match return_type {
        Some(rt) => head.push(@doc.text(": \{rt}"))
        None => ()
      }
      head.push(@doc.text(" =>"))
      match body_stmts {
        Some(stmts) =>
          @doc.concat([
            @doc.concat(head),
            @doc.text(" "),
            block_to_doc(stmts, opts),
          ])
        None =>
          match body_expr {
            Some(e) =>
              @doc.group(
                @doc.concat([
                  @doc.concat(head),
                  @doc.indent(@doc.concat([@doc.line(), expr_to_doc(e, opts)])),
                ]),
              )
            None => @doc.concat(head)
          }
      }
    }
  }
}

///|
fn stmt_to_doc(stmt : Stmt, opts : JsPrintOptions) -> @doc.Doc {
  match stmt {
    CommentStmt(c) => @doc.text(c.raw)
    TrailingCommentStmt(c) => @doc.text(c.raw)
    ImportStmt(
      default_name~,
      namespace_name~,
      named~,
      source_raw~,
      source_quote~,
    ) => {
      let clauses : Array[@doc.Doc] = []
      match default_name {
        Some(d) => clauses.push(@doc.text(d))
        None => ()
      }
      match namespace_name {
        Some(ns) => clauses.push(@doc.text("* as \{ns}"))
        None => ()
      }
      if !named.is_empty() {
        let spec_docs : Array[@doc.Doc] = []
        for s in named {
          spec_docs.push(@doc.text(s))
        }
        let edge = if opts.bracket_spacing {
          @doc.line()
        } else {
          @doc.softline()
        }
        let trailing = match opts.trailing_comma {
          None => @doc.empty()
          Es5 | All => @doc.if_break(@doc.text(","))
        }
        clauses.push(
          @doc.group(
            @doc.concat([
              @doc.text("{"),
              @doc.indent(
                @doc.concat([
                  edge,
                  @doc.join(
                    @doc.concat([@doc.text(","), @doc.line()]),
                    spec_docs,
                  ),
                  trailing,
                ]),
              ),
              edge,
              @doc.text("}"),
            ]),
          ),
        )
      }
      let src_lit = format_string_literal(
        source_raw,
        source_quote,
        opts.single_quote,
      )
      if clauses.is_empty() {
        @doc.concat([@doc.text("import "), @doc.text(src_lit), semi_doc(opts)])
      } else {
        @doc.concat([
          @doc.text("import "),
          @doc.join(@doc.text(", "), clauses),
          @doc.text(" from "),
          @doc.text(src_lit),
          semi_doc(opts),
        ])
      }
    }
    ExportDefault(e) =>
      @doc.concat([
        @doc.text("export default "),
        expr_to_doc(e, opts),
        semi_doc(opts),
      ])
    ExportNamed(inner) =>
      @doc.concat([@doc.text("export "), stmt_to_doc(inner, opts)])
    TypeAlias(name~, value~) =>
      @doc.concat([@doc.text("type \{name} = \{value}"), semi_doc(opts)])
    InterfaceDecl(name~, fields~) => {
      if fields.is_empty() {
        return @doc.text("interface \{name} {}")
      }
      let parts : Array[@doc.Doc] = []
      for i = 0; i < fields.length(); i = i + 1 {
        let f = fields[i]
        if i > 0 {
          parts.push(@doc.hardline())
        }
        let opt = if f.optional { "?" } else { "" }
        parts.push(
          @doc.concat([
            @doc.text("\{f.name}\{opt}: \{f.type_ann}"),
            semi_doc(opts),
          ]),
        )
      }
      @doc.concat([
        @doc.text("interface \{name} {"),
        @doc.indent(@doc.concat([@doc.hardline(), @doc.concat(parts)])),
        @doc.hardline(),
        @doc.text("}"),
      ])
    }
    VarDecl(kind~, name~, type_ann~, init~) => {
      let parts : Array[@doc.Doc] = [
        @doc.text("\{kind} "),
        binding_to_doc(name, opts),
      ]
      match type_ann {
        Some(t) => parts.push(@doc.text(": \{t}"))
        None => ()
      }
      match init {
        Some(e) => {
          parts.push(@doc.text(" = "))
          parts.push(expr_to_doc(e, opts))
        }
        None => ()
      }
      parts.push(semi_doc(opts))
      @doc.concat(parts)
    }
    FuncDecl(is_async~, name~, params~, return_type~, body~) => {
      let head : Array[@doc.Doc] = []
      if is_async {
        head.push(@doc.text("async "))
      }
      head.push(@doc.text("function \{name}"))
      head.push(params_to_doc(params, opts))
      match return_type {
        Some(rt) => head.push(@doc.text(": \{rt}"))
        None => ()
      }
      head.push(@doc.text(" "))
      head.push(block_to_doc(body, opts))
      @doc.concat(head)
    }
    IfStmt(cond~, then_body~, then_braced~, else_if~, else_body~, else_braced~) => {
      let then_doc = if then_braced {
        @doc.concat([@doc.text(" "), block_to_doc(then_body, opts)])
      } else {
        @doc.indent(@doc.concat([@doc.line(), stmt_to_doc(then_body[0], opts)]))
      }
      let parts : Array[@doc.Doc] = [
        @doc.text("if ("),
        expr_to_doc(cond, opts),
        @doc.text(")"),
        then_doc,
      ]
      match else_if {
        Some(ei) => {
          parts.push(
            if then_braced {
              @doc.text(" else ")
            } else {
              @doc.concat([@doc.hardline(), @doc.text("else ")])
            },
          )
          parts.push(stmt_to_doc(ei, opts))
        }
        None =>
          match else_body {
            Some(eb) => {
              parts.push(
                if then_braced {
                  @doc.text(" else")
                } else {
                  @doc.concat([@doc.hardline(), @doc.text("else")])
                },
              )
              if else_braced {
                parts.push(@doc.text(" "))
                parts.push(block_to_doc(eb, opts))
              } else {
                parts.push(
                  @doc.indent(
                    @doc.concat([@doc.line(), stmt_to_doc(eb[0], opts)]),
                  ),
                )
              }
            }
            None => ()
          }
      }
      if !then_braced || (else_body is Some(_) && !else_braced) {
        @doc.group(@doc.concat(parts))
      } else {
        @doc.concat(parts)
      }
    }
    WhileStmt(cond~, body~, braced~) => {
      let body_doc = if braced {
        @doc.concat([@doc.text(" "), block_to_doc(body, opts)])
      } else {
        @doc.indent(@doc.concat([@doc.line(), stmt_to_doc(body[0], opts)]))
      }
      let d = @doc.concat([
        @doc.text("while ("),
        expr_to_doc(cond, opts),
        @doc.text(")"),
        body_doc,
      ])
      if braced {
        d
      } else {
        @doc.group(d)
      }
    }
    ForStmt(init~, cond~, update~, body~, braced~) => {
      let init_doc = match init {
        None => @doc.empty()
        Some(VarDecl(kind~, name~, type_ann~, init=vinit)) => {
          let p : Array[@doc.Doc] = [@doc.text("\{kind} \{name}")]
          match type_ann {
            Some(t) => p.push(@doc.text(": \{t}"))
            None => ()
          }
          match vinit {
            Some(e) => {
              p.push(@doc.text(" = "))
              p.push(expr_to_doc(e, opts))
            }
            None => ()
          }
          @doc.concat(p)
        }
        Some(ExprStmt(e)) => expr_to_doc(e, opts)
        Some(other) => stmt_to_doc(other, opts)
      }
      let cond_doc = match cond {
        None => @doc.empty()
        Some(c) => @doc.concat([@doc.text(" "), expr_to_doc(c, opts)])
      }
      let upd_doc = match update {
        None => @doc.empty()
        Some(u) => @doc.concat([@doc.text(" "), expr_to_doc(u, opts)])
      }
      let body_doc = if braced {
        @doc.concat([@doc.text(" "), block_to_doc(body, opts)])
      } else {
        @doc.indent(@doc.concat([@doc.line(), stmt_to_doc(body[0], opts)]))
      }
      let d = @doc.concat([
        @doc.text("for ("),
        init_doc,
        @doc.text(";"),
        cond_doc,
        @doc.text(";"),
        upd_doc,
        @doc.text(")"),
        body_doc,
      ])
      if braced {
        d
      } else {
        @doc.group(d)
      }
    }
    ForOfInStmt(is_await~, kind~, var_name~, is_of~, iterable~, body~, braced~) => {
      let kw = if is_await { "for await (" } else { "for (" }
      let decl_doc = if kind.is_empty() {
        binding_to_doc(var_name, opts)
      } else {
        @doc.concat([@doc.text("\{kind} "), binding_to_doc(var_name, opts)])
      }
      let op = if is_of { " of " } else { " in " }
      let body_doc = if braced {
        @doc.concat([@doc.text(" "), block_to_doc(body, opts)])
      } else {
        @doc.indent(@doc.concat([@doc.line(), stmt_to_doc(body[0], opts)]))
      }
      let d = @doc.concat([
        @doc.text(kw),
        decl_doc,
        @doc.text(op),
        expr_to_doc(iterable, opts),
        @doc.text(")"),
        body_doc,
      ])
      if braced {
        d
      } else {
        @doc.group(d)
      }
    }
    TryStmt(try_body~, catch_param~, catch_body~, finally_body~) => {
      let parts : Array[@doc.Doc] = [
        @doc.text("try "),
        block_to_doc(try_body, opts),
      ]
      match catch_body {
        Some(cb) => {
          parts.push(@doc.text(" catch "))
          match catch_param {
            Some(cp) => parts.push(@doc.text("(\{cp}) "))
            None => ()
          }
          parts.push(block_to_doc(cb, opts))
        }
        None => ()
      }
      match finally_body {
        Some(fb) => {
          parts.push(@doc.text(" finally "))
          parts.push(block_to_doc(fb, opts))
        }
        None => ()
      }
      @doc.concat(parts)
    }
    SwitchStmt(discriminant~, cases~) => {
      if cases.is_empty() {
        return @doc.concat([
          @doc.text("switch ("),
          expr_to_doc(discriminant, opts),
          @doc.text(") {}"),
        ])
      }
      let case_docs : Array[@doc.Doc] = []
      for i = 0; i < cases.length(); i = i + 1 {
        let sc = cases[i]
        if i > 0 {
          case_docs.push(@doc.hardline())
        }
        let header = match sc.test_expr {
          Some(e) =>
            @doc.concat([
              @doc.text("case "),
              expr_to_doc(e, opts),
              @doc.text(":"),
            ])
          None => @doc.text("default:")
        }
        if sc.body.is_empty() {
          case_docs.push(header)
        } else {
          case_docs.push(
            @doc.concat([
              header,
              @doc.indent(
                @doc.concat([@doc.hardline(), render_stmt_list(sc.body, opts)]),
              ),
            ]),
          )
        }
      }
      @doc.concat([
        @doc.text("switch ("),
        expr_to_doc(discriminant, opts),
        @doc.text(") {"),
        @doc.indent(@doc.concat([@doc.hardline(), @doc.concat(case_docs)])),
        @doc.hardline(),
        @doc.text("}"),
      ])
    }
    BreakStmt => @doc.concat([@doc.text("break"), semi_doc(opts)])
    ContinueStmt => @doc.concat([@doc.text("continue"), semi_doc(opts)])
    ClassDecl(name~, super_name~, members~) => {
      let head : Array[@doc.Doc] = [@doc.text("class \{name}")]
      match super_name {
        Some(sup) => head.push(@doc.text(" extends \{sup}"))
        None => ()
      }
      if members.is_empty() {
        head.push(@doc.text(" {}"))
        return @doc.concat(head)
      }
      head.push(@doc.text(" {"))
      let body_parts : Array[@doc.Doc] = []
      for i = 0; i < members.length(); i = i + 1 {
        if i > 0 {
          body_parts.push(@doc.hardline())
        }
        match members[i] {
          CommentMember(c) => body_parts.push(@doc.text(c.raw))
          Field(is_static~, name=fname, type_ann~, init~) => {
            let fparts : Array[@doc.Doc] = []
            if is_static {
              fparts.push(@doc.text("static "))
            }
            fparts.push(@doc.text(fname))
            match type_ann {
              Some(t) => fparts.push(@doc.text(": \{t}"))
              None => ()
            }
            match init {
              Some(e) => {
                fparts.push(@doc.text(" = "))
                fparts.push(expr_to_doc(e, opts))
              }
              None => ()
            }
            fparts.push(semi_doc(opts))
            body_parts.push(@doc.concat(fparts))
          }
          Method(
            is_async~,
            is_static~,
            kind~,
            name=mname,
            params~,
            return_type~,
            body~,
          ) => {
            let mparts : Array[@doc.Doc] = []
            if is_static {
              mparts.push(@doc.text("static "))
            }
            if is_async {
              mparts.push(@doc.text("async "))
            }
            if !kind.is_empty() {
              mparts.push(@doc.text("\{kind} "))
            }
            mparts.push(@doc.text(mname))
            mparts.push(params_to_doc(params, opts))
            match return_type {
              Some(rt) => mparts.push(@doc.text(": \{rt}"))
              None => ()
            }
            mparts.push(@doc.text(" "))
            mparts.push(block_to_doc(body, opts))
            body_parts.push(@doc.concat(mparts))
          }
        }
      }
      @doc.concat([
        @doc.concat(head),
        @doc.indent(@doc.concat([@doc.hardline(), @doc.concat(body_parts)])),
        @doc.hardline(),
        @doc.text("}"),
      ])
    }
    ReturnStmt(expr_opt) =>
      match expr_opt {
        None => @doc.concat([@doc.text("return"), semi_doc(opts)])
        Some(e) =>
          @doc.concat([
            @doc.text("return "),
            expr_to_doc(e, opts),
            semi_doc(opts),
          ])
      }
    ThrowStmt(e) =>
      @doc.concat([@doc.text("throw "), expr_to_doc(e, opts), semi_doc(opts)])
    ExprStmt(e) => @doc.concat([expr_to_doc(e, opts), semi_doc(opts)])
  }
}

///|
/// 将 Program AST 转换为 Doc IR
pub fn program_to_doc(
  prog : Program,
  opts~ : JsPrintOptions = JsPrintOptions::default(),
) -> @doc.Doc {
  render_stmt_list(prog.stmts, opts)
}

///|
/// 格式化 JavaScript / TypeScript 源代码
pub fn format_js(
  source : String,
  opts~ : JsPrintOptions = JsPrintOptions::default(),
) -> String raise JsParseError {
  let prog = parse_js(source)
  let ir = program_to_doc(prog, opts~)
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

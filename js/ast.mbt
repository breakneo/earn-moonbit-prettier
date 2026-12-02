///|
/// JS / TS 注释节点
#derive(Debug, Eq)
pub(all) struct JsComment {
  is_line : Bool
  raw : String
  line : Int32
}

///|
/// 函数参数（支持可选类型标注与默认值）
#derive(Debug, Eq)
pub(all) struct Param {
  name : String
  type_ann : String?
  default_val : Expr?
}

///|
/// 对象字面量属性
#derive(Debug, Eq)
pub(all) enum ObjectProp {
  KeyValue(key~ : String, value~ : Expr, shorthand~ : Bool)
  Spread(Expr)
}

///|
/// JS / TS 表达式 AST
#derive(Debug, Eq)
pub(all) enum Expr {
  Ident(String)
  NumberLit(String)
  StringLit(raw~ : String, quote~ : Char)
  TemplateLit(String)
  BoolLit(Bool)
  NullLit
  ArrayLit(Array[Expr])
  ObjectLit(Array[ObjectProp])
  Unary(op~ : String, arg~ : Expr)
  Update(op~ : String, arg~ : Expr, prefix~ : Bool)
  Binary(op~ : String, left~ : Expr, right~ : Expr)
  Assign(op~ : String, left~ : Expr, right~ : Expr)
  Ternary(cond~ : Expr, then_expr~ : Expr, else_expr~ : Expr)
  Member(object~ : Expr, property~ : String, optional~ : Bool)
  Index(object~ : Expr, index~ : Expr)
  Call(callee~ : Expr, args~ : Array[Expr])
  NewExpr(callee~ : Expr, args~ : Array[Expr])
  SpreadExpr(Expr)
  ArrowFn(
    is_async~ : Bool,
    params~ : Array[Param],
    return_type~ : String?,
    body_expr~ : Expr?,
    body_stmts~ : Array[Stmt]?,
  )
  Paren(Expr)
}

///|
/// TypeScript Interface 成员
#derive(Debug, Eq)
pub(all) struct InterfaceField {
  name : String
  optional : Bool
  type_ann : String
}

///|
/// Class 成员 AST（字段、方法与独立注释）
#derive(Debug, Eq)
pub(all) enum ClassMember {
  CommentMember(JsComment)
  Field(is_static~ : Bool, name~ : String, type_ann~ : String?, init~ : Expr?)
  Method(
    is_async~ : Bool,
    is_static~ : Bool,
    kind~ : String,
    name~ : String,
    params~ : Array[Param],
    return_type~ : String?,
    body~ : Array[Stmt],
  )
}

///|
/// Switch 分支节点（test_expr 为 None 时表示 default 分支）
#derive(Debug, Eq)
pub(all) struct SwitchCase {
  test_expr : Expr?
  body : Array[Stmt]
}

///|
/// JS / TS 语句 AST
#derive(Debug, Eq)
pub(all) enum Stmt {
  CommentStmt(JsComment)
  TrailingCommentStmt(JsComment)
  ImportStmt(
    default_name~ : String?,
    namespace_name~ : String?,
    named~ : Array[String],
    source_raw~ : String,
    source_quote~ : Char,
  )
  ExportDefault(Expr)
  ExportNamed(Stmt)
  TypeAlias(name~ : String, value~ : String)
  InterfaceDecl(name~ : String, fields~ : Array[InterfaceField])
  VarDecl(kind~ : String, name~ : String, type_ann~ : String?, init~ : Expr?)
  FuncDecl(
    is_async~ : Bool,
    name~ : String,
    params~ : Array[Param],
    return_type~ : String?,
    body~ : Array[Stmt],
  )
  IfStmt(
    cond~ : Expr,
    then_body~ : Array[Stmt],
    then_braced~ : Bool,
    else_if~ : Stmt?,
    else_body~ : Array[Stmt]?,
    else_braced~ : Bool,
  )
  WhileStmt(cond~ : Expr, body~ : Array[Stmt], braced~ : Bool)
  ForStmt(
    init~ : Stmt?,
    cond~ : Expr?,
    update~ : Expr?,
    body~ : Array[Stmt],
    braced~ : Bool,
  )
  ForOfInStmt(
    is_await~ : Bool,
    kind~ : String,
    var_name~ : String,
    is_of~ : Bool,
    iterable~ : Expr,
    body~ : Array[Stmt],
    braced~ : Bool,
  )
  TryStmt(
    try_body~ : Array[Stmt],
    catch_param~ : String?,
    catch_body~ : Array[Stmt]?,
    finally_body~ : Array[Stmt]?,
  )
  SwitchStmt(discriminant~ : Expr, cases~ : Array[SwitchCase])
  BreakStmt
  ContinueStmt
  ClassDecl(
    name~ : String,
    super_name~ : String?,
    members~ : Array[ClassMember],
  )
  ReturnStmt(Expr?)
  ThrowStmt(Expr)
  ExprStmt(Expr)
}

///|
/// JS / TS 顶层程序 AST
#derive(Debug, Eq)
pub(all) struct Program {
  stmts : Array[Stmt]
}

///|
/// JS / TS 解析错误
#derive(Debug, Eq)
pub suberror JsParseError {
  JsParseError(message~ : String, line~ : Int32, column~ : Int32)
}

///|
pub impl Show for JsParseError with fn output(self, logger) {
  match self {
    JsParseError(message~, line~, column~) =>
      logger.write_string("JsParseError(\{line}:\{column}): \{message}")
  }
}

///|
pub fn JsParseError::to_string(self : JsParseError) -> String {
  Show::to_string(self)
}

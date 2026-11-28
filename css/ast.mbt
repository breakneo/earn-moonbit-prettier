///|
/// CSS 样式表节点（支持标准规则、嵌套规则、@规则、声明与注释）
#derive(Debug, Eq)
pub(all) enum CssNode {
  Rule(selectors~ : Array[String], body~ : Array[CssNode])
  AtRule(name~ : String, params~ : String, body~ : Array[CssNode]?)
  Declaration(property~ : String, value~ : String, important~ : Bool)
  Comment(String)
}

///|
/// CSS 样式表顶层 AST
#derive(Debug, Eq)
pub(all) struct Stylesheet {
  nodes : Array[CssNode]
}

///|
/// CSS 解析错误
#derive(Debug, Eq)
pub suberror CssParseError {
  CssParseError(message~ : String, line~ : Int32, column~ : Int32)
}

///|
pub impl Show for CssParseError with fn output(self, logger) {
  match self {
    CssParseError(message~, line~, column~) =>
      logger.write_string("CssParseError(\{line}:\{column}): \{message}")
  }
}

///|
pub fn CssParseError::to_string(self : CssParseError) -> String {
  Show::to_string(self)
}

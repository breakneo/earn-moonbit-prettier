///|
/// HTML5 标签属性节点
#derive(Debug, Eq)
pub(all) struct HtmlAttr {
  name : String
  value : String?
}

///|
/// HTML5 AST 节点
#derive(Debug, Eq)
pub(all) enum HtmlNode {
  Doctype(String)
  Comment(String)
  Text(raw~ : String, leading_ws~ : Bool, trailing_ws~ : Bool)
  Element(
    tag~ : String,
    attrs~ : Array[HtmlAttr],
    children~ : Array[HtmlNode],
    self_closing~ : Bool,
  )
  RawTextElement(tag~ : String, attrs~ : Array[HtmlAttr], raw_body~ : String)
}

///|
/// HTML5 顶层文档 AST
#derive(Debug, Eq)
pub(all) struct HtmlDocument {
  nodes : Array[HtmlNode]
}

///|
/// HTML5 解析错误
#derive(Debug, Eq)
pub suberror HtmlParseError {
  HtmlParseError(message~ : String, line~ : Int32, column~ : Int32)
}

///|
pub impl Show for HtmlParseError with fn output(self, logger) {
  match self {
    HtmlParseError(message~, line~, column~) =>
      logger.write_string("HtmlParseError(\{line}:\{column}): \{message}")
  }
}

///|
pub fn HtmlParseError::to_string(self : HtmlParseError) -> String {
  Show::to_string(self)
}

///|
/// 判断标签名是否为 HTML5 Void Element（无闭合标签）
pub fn is_void_element(tag : String) -> Bool {
  match tag.to_lower() {
    "area"
    | "base"
    | "br"
    | "col"
    | "embed"
    | "hr"
    | "img"
    | "input"
    | "link"
    | "meta"
    | "param"
    | "source"
    | "track"
    | "wbr" => true
    _ => false
  }
}

///|
/// 判断标签是否为常见行内元素（影响 Prettier CSS 空白敏感折行）
pub fn is_inline_element(tag : String) -> Bool {
  match tag.to_lower() {
    "a"
    | "abbr"
    | "b"
    | "bdi"
    | "bdo"
    | "br"
    | "button"
    | "cite"
    | "code"
    | "data"
    | "dfn"
    | "em"
    | "i"
    | "img"
    | "input"
    | "kbd"
    | "label"
    | "mark"
    | "q"
    | "s"
    | "samp"
    | "small"
    | "span"
    | "strong"
    | "sub"
    | "sup"
    | "time"
    | "u"
    | "var" => true
    _ => false
  }
}

///|
/// JSON / JSONC 注释类型
#derive(Debug, Eq)
pub(all) enum CommentKind {
  Line
  Block
}

///|
/// 源码注释节点，记录原始文本与起止行号以判断同行尾随注释
#derive(Debug, Eq)
pub(all) struct Comment {
  kind : CommentKind
  raw : String
  start_line : Int32
  end_line : Int32
}

///|
/// JSON 对象键值对成员（携带前后注释）
#derive(Debug, Eq)
pub(all) struct Member {
  key_raw : String
  value : JsonNode
  leading_comments : Array[Comment]
  trailing_comment : Comment?
}

///|
/// JSON 数组元素（携带前后注释）
#derive(Debug, Eq)
pub(all) struct ArrayItem {
  value : JsonNode
  leading_comments : Array[Comment]
  trailing_comment : Comment?
}

///|
/// 保真 JSON / JSONC AST 节点（数字与字符串保留原始字面量防精度损失）
#derive(Debug, Eq)
pub(all) enum JsonNode {
  Null
  Bool(Bool)
  Number(String)
  StringLit(String)
  Array(items~ : Array[ArrayItem], dangling_comments~ : Array[Comment])
  Object(
    members~ : Array[Member],
    dangling_comments~ : Array[Comment],
    multiline~ : Bool,
  )
}

///|
/// JSON / JSONC 顶层文档（含文档级前后注释）
#derive(Debug, Eq)
pub(all) struct JsonDocument {
  leading_comments : Array[Comment]
  root : JsonNode
  trailing_comments : Array[Comment]
}

///|
/// JSON / JSONC 解析错误（携带精确行列号）
#derive(Debug, Eq)
pub suberror JsonParseError {
  JsonParseError(message~ : String, line~ : Int32, column~ : Int32)
}

///|
pub impl Show for JsonParseError with fn output(self, logger) {
  match self {
    JsonParseError(message~, line~, column~) =>
      logger.write_string("JsonParseError(\{line}:\{column}): \{message}")
  }
}

///|
/// 返回可读错误信息
pub fn JsonParseError::to_string(self : JsonParseError) -> String {
  Show::to_string(self)
}

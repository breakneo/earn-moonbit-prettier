///|
/// 尾随逗号策略（对齐 Prettier `trailingComma` 选项）
#derive(Debug, Eq)
pub(all) enum TrailingComma {
  None
  Es5
  All
}

///|
/// 支持的格式化语言（对齐 Prettier `parser` 选项）
#derive(Debug, Eq)
pub(all) enum Language {
  Json
  Jsonc
  Css
  Html
  JavaScript
  TypeScript
  Markdown
}

///|
/// 代码格式化配置项（默认值与 Prettier 3.x 官方默认值完全一致）
#derive(Debug, Eq)
pub(all) struct FormatOptions {
  print_width : Int32
  tab_width : Int32
  use_tabs : Bool
  semi : Bool
  single_quote : Bool
  trailing_comma : TrailingComma
  bracket_spacing : Bool
  insert_final_newline : Bool
}

///|
/// 返回与 Prettier 3.x 一致的默认配置
pub fn FormatOptions::default() -> FormatOptions {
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
/// 规范化配置项边界，防止非法宽度导致排版异常
pub fn FormatOptions::normalized(self : FormatOptions) -> FormatOptions {
  let print_width = if self.print_width < 1 { 1 } else { self.print_width }
  let tab_width = if self.tab_width < 1 { 1 } else { self.tab_width }
  { ..self, print_width, tab_width, }
}

///|
/// 格式化错误类型，携带源码精确行列位置以便 IDE / CLI 诊断
#derive(Debug, Eq)
pub suberror FormatError {
  SyntaxError(message~ : String, line~ : Int32, column~ : Int32)
  UnsupportedLanguage(String)
}

///|
/// 构造语法错误
pub fn FormatError::syntax(
  message : String,
  line : Int32,
  column : Int32,
) -> FormatError {
  SyntaxError(message~, line~, column~)
}

///|
/// 构造不支持语言错误
pub fn FormatError::unsupported(name : String) -> FormatError {
  UnsupportedLanguage(name)
}

///|
pub impl Show for FormatError with fn output(self, logger) {
  match self {
    SyntaxError(message~, line~, column~) =>
      logger.write_string("SyntaxError(\{line}:\{column}): \{message}")
    UnsupportedLanguage(name) =>
      logger.write_string("UnsupportedLanguage: \{name}")
  }
}

///|
/// 将格式化错误转换为可读字符串
pub fn FormatError::to_string(self : FormatError) -> String {
  Show::to_string(self)
}

///|
/// 根据文件名后缀或解析器别名推断语言类型
pub fn infer_language(name_or_path : String) -> Language? {
  let lower = name_or_path.to_lower()
  if lower == "jsonc" ||
    lower.has_suffix(".jsonc") ||
    lower.has_suffix("tsconfig.json") {
    Some(Jsonc)
  } else if lower == "json" || lower.has_suffix(".json") {
    Some(Json)
  } else if lower == "css" || lower.has_suffix(".css") {
    Some(Css)
  } else if lower == "html" ||
    lower.has_suffix(".html") ||
    lower.has_suffix(".htm") {
    Some(Html)
  } else if lower == "js" ||
    lower == "javascript" ||
    lower == "babel" ||
    lower.has_suffix(".js") ||
    lower.has_suffix(".mjs") ||
    lower.has_suffix(".cjs") ||
    lower.has_suffix(".jsx") {
    Some(JavaScript)
  } else if lower == "ts" ||
    lower == "typescript" ||
    lower.has_suffix(".ts") ||
    lower.has_suffix(".mts") ||
    lower.has_suffix(".cts") ||
    lower.has_suffix(".tsx") {
    Some(TypeScript)
  } else if lower == "md" ||
    lower == "markdown" ||
    lower.has_suffix(".md") ||
    lower.has_suffix(".markdown") {
    Some(Markdown)
  } else {
    None
  }
}

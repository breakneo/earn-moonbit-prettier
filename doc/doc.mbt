///|
/// Wadler-Lindig 文档中间表示（IR），对齐 Prettier Document Builder 核心原语
#derive(Debug, Eq)
pub(all) enum Doc {
  Empty
  Text(String)
  Concat(Array[Doc])
  Indent(Doc)
  Dedent(Doc)
  Group(Doc, should_break~ : Bool)
  Line
  SoftLine
  HardLine
  LiteralLine
  IfBreak(break_doc~ : Doc, flat_doc~ : Doc)
  LineSuffix(Doc)
  Fill(Array[Doc])
  BreakParent
}

///|
/// 打印器布局配置
#derive(Debug, Eq)
pub(all) struct PrintConfig {
  print_width : Int32
  tab_width : Int32
  use_tabs : Bool
}

///|
/// 默认打印配置（80 列宽，2 空格缩进）
pub fn PrintConfig::default() -> PrintConfig {
  { print_width: 80, tab_width: 2, use_tabs: false, }
}

///|
/// 空文档
pub fn empty() -> Doc {
  Empty
}

///|
/// 文本原子节点（不应包含未转义的换行符）
pub fn text(s : String) -> Doc {
  if s.is_empty() {
    Empty
  } else {
    Text(s)
  }
}

///|
/// 拼接多个文档节点（自动拍平空节点以减少树深）
pub fn concat(parts : Array[Doc]) -> Doc {
  let out : Array[Doc] = []
  for part in parts {
    match part {
      Empty => ()
      Concat(inner) =>
        for item in inner {
          match item {
            Empty => ()
            _ => out.push(item)
          }
        }
      _ => out.push(part)
    }
  }
  match out {
    [] => Empty
    [single] => single
    _ => Concat(out)
  }
}

///|
/// 增加一层缩进
pub fn indent(doc : Doc) -> Doc {
  match doc {
    Empty => Empty
    _ => Indent(doc)
  }
}

///|
/// 减少一层缩进
pub fn dedent(doc : Doc) -> Doc {
  match doc {
    Empty => Empty
    _ => Dedent(doc)
  }
}

///|
/// 逻辑分组：优先尝试单行（Flat），超出宽度或内部强制换行时切换为多行（Break）
pub fn group(doc : Doc, should_break~ : Bool = false) -> Doc {
  match doc {
    Empty => Empty
    _ => Group(doc, should_break~)
  }
}

///|
/// 软空格换行：单行时为空格，多行时换行并缩进
pub fn line() -> Doc {
  Line
}

///|
/// 零宽软换行：单行时为空串，多行时换行并缩进
pub fn softline() -> Doc {
  SoftLine
}

///|
/// 强制换行并缩进（同时向上打断外层 Group）
pub fn hardline() -> Doc {
  HardLine
}

///|
/// 字面强制换行（不附加缩进，同时向上打断外层 Group）
pub fn literalline() -> Doc {
  LiteralLine
}

///|
/// 按外层 Group 是否展开选择不同文档（常用于尾随逗号、括号内空格）
pub fn if_break(break_doc : Doc, flat_doc~ : Doc = Empty) -> Doc {
  IfBreak(break_doc~, flat_doc~)
}

///|
/// 行尾延迟片段（如行尾注释），推迟到当前行真正换行前输出
pub fn line_suffix(doc : Doc) -> Doc {
  match doc {
    Empty => Empty
    _ => LineSuffix(doc)
  }
}

///|
/// 贪婪段落折行容器（输入形如 [content0, sep0, content1, sep1, ...]）
pub fn fill(parts : Array[Doc]) -> Doc {
  if parts.is_empty() {
    Empty
  } else {
    Fill(parts)
  }
}

///|
/// 显式打断外层 Group
pub fn break_parent() -> Doc {
  BreakParent
}

///|
/// 使用分隔符拼接文档数组
pub fn join(sep : Doc, items : Array[Doc]) -> Doc {
  if items.is_empty() {
    return Empty
  }
  let parts : Array[Doc] = []
  for i = 0; i < items.length(); i = i + 1 {
    if i > 0 {
      parts.push(sep)
    }
    parts.push(items[i])
  }
  concat(parts)
}

///|
#derive(Eq)
priv enum Mode {
  Flat
  Break
}

///|
priv struct Command {
  indent : Int32
  mode : Mode
  doc : Doc
}

///|
/// 自底向上传播强制换行标记：若 Group 内含 HardLine / LiteralLine / BreakParent，
/// 则将其标记为 should_break = true，确保与 Prettier 的 Group 展开语义完全一致
fn propagate_breaks(doc : Doc) -> (Doc, Bool) {
  match doc {
    Empty | Text(_) | Line | SoftLine => (doc, false)
    HardLine | LiteralLine | BreakParent => (doc, true)
    Indent(inner) => {
      let (d, brk) = propagate_breaks(inner)
      (Indent(d), brk)
    }
    Dedent(inner) => {
      let (d, brk) = propagate_breaks(inner)
      (Dedent(d), brk)
    }
    LineSuffix(inner) => {
      let (d, _) = propagate_breaks(inner)
      (LineSuffix(d), false)
    }
    IfBreak(break_doc~, flat_doc~) => {
      let (bd, _) = propagate_breaks(break_doc)
      let (fd, fbrk) = propagate_breaks(flat_doc)
      (IfBreak(break_doc=bd, flat_doc=fd), fbrk)
    }
    Concat(parts) => {
      let out : Array[Doc] = []
      let mut any_break = false
      for p in parts {
        let (d, brk) = propagate_breaks(p)
        if brk {
          any_break = true
        }
        out.push(d)
      }
      (Concat(out), any_break)
    }
    Fill(parts) => {
      let out : Array[Doc] = []
      let mut any_break = false
      for p in parts {
        let (d, brk) = propagate_breaks(p)
        if brk {
          any_break = true
        }
        out.push(d)
      }
      (Fill(out), any_break)
    }
    Group(inner, should_break~) => {
      let (d, inner_brk) = propagate_breaks(inner)
      let brk = should_break || inner_brk
      (Group(d, should_break=brk), brk)
    }
  }
}

///|
/// 判断在剩余列宽 `rem` 内，将 `next` 按 Flat 模式排版是否能在一行内放下
fn fits(
  next : Command,
  rest_cmds : Array[Command],
  rem_init : Int32,
  has_line_suffix : Bool,
) -> Bool {
  let mut rem = rem_init
  let mut rest_idx = rest_cmds.length()
  let stack : Array[Command] = [next]
  while rem >= 0 {
    let cmd = match stack.pop() {
      Some(c) => c
      None =>
        if rest_idx == 0 {
          return true
        } else {
          rest_idx = rest_idx - 1
          rest_cmds[rest_idx]
        }
    }
    match cmd.doc {
      Empty | BreakParent => ()
      Text(s) => rem = rem - s.char_length()
      Concat(parts) =>
        for i = parts.length() - 1; i >= 0; i = i - 1 {
          stack.push({ indent: cmd.indent, mode: cmd.mode, doc: parts[i], })
        }
      Indent(inner) =>
        stack.push({ indent: cmd.indent + 1, mode: cmd.mode, doc: inner, })
      Dedent(inner) => {
        let next_indent = if cmd.indent > 0 { cmd.indent - 1 } else { 0 }
        stack.push({ indent: next_indent, mode: cmd.mode, doc: inner, })
      }
      Group(inner, should_break~) => {
        let m = if should_break { Mode::Break } else { cmd.mode }
        if should_break && cmd.mode == Mode::Flat {
          return false
        }
        stack.push({ indent: cmd.indent, mode: m, doc: inner, })
      }
      IfBreak(break_doc~, flat_doc~) => {
        let chosen = match cmd.mode {
          Break => break_doc
          Flat => flat_doc
        }
        stack.push({ indent: cmd.indent, mode: cmd.mode, doc: chosen, })
      }
      Line =>
        match cmd.mode {
          Flat => rem = rem - 1
          Break => return true
        }
      SoftLine =>
        match cmd.mode {
          Flat => ()
          Break => return true
        }
      HardLine | LiteralLine =>
        match cmd.mode {
          Flat => return false
          Break => return true
        }
      LineSuffix(_) => if has_line_suffix { () }
      Fill(parts) =>
        for i = parts.length() - 1; i >= 0; i = i - 1 {
          stack.push({ indent: cmd.indent, mode: cmd.mode, doc: parts[i], })
        }
    }
  }
  false
}

///|
/// 去掉当前行末尾的多余空格或制表符（保证无尾随空白）
fn trim_trailing_spaces(out : Array[String]) -> Unit {
  while !out.is_empty() {
    let last = out[out.length() - 1]
    if last == " " || last == "\t" {
      let _ = out.pop()
      continue
    }
    // 处理字符串尾部空白
    let chars = last.iter().collect()
    let mut end = chars.length()
    while end > 0 && (chars[end - 1] == ' ' || chars[end - 1] == '\t') {
      end = end - 1
    }
    if end == 0 {
      let _ = out.pop()
      continue
    }
    if end < chars.length() {
      let trimmed = String::from_array(chars[:end])
      out[out.length() - 1] = trimmed
    }
    break
  }
}

///|
/// 生成指定层级的缩进字符串与视觉列宽
fn make_indent(level : Int32, config : PrintConfig) -> (String, Int32) {
  if level <= 0 {
    return ("", 0)
  }
  let width = level * config.tab_width
  if config.use_tabs {
    (String::make(level, '\t'), width)
  } else {
    (String::make(width, ' '), width)
  }
}

///|
/// 将 Doc 中间表示渲染为最终格式化字符串
pub fn print_doc(
  doc : Doc,
  config~ : PrintConfig = PrintConfig::default(),
) -> String {
  let width = if config.print_width < 1 { 1 } else { config.print_width }
  let tab_width = if config.tab_width < 1 { 1 } else { config.tab_width }
  let norm_cfg : PrintConfig = {
    print_width: width,
    tab_width,
    use_tabs: config.use_tabs,
  }
  let (prepared, _) = propagate_breaks(doc)
  let cmds : Array[Command] = [{ indent: 0, mode: Mode::Break, doc: prepared, }]
  let line_suffixes : Array[Command] = []
  let out : Array[String] = []
  let mut pos : Int32 = 0

  while !cmds.is_empty() {
    let cmd = match cmds.pop() {
      Some(c) => c
      None => break
    }
    match cmd.doc {
      Empty | BreakParent => ()
      Text(s) => {
        out.push(s)
        pos = pos + s.char_length()
      }
      Concat(parts) =>
        for i = parts.length() - 1; i >= 0; i = i - 1 {
          cmds.push({ indent: cmd.indent, mode: cmd.mode, doc: parts[i], })
        }
      Indent(inner) =>
        cmds.push({ indent: cmd.indent + 1, mode: cmd.mode, doc: inner, })
      Dedent(inner) => {
        let next_indent = if cmd.indent > 0 { cmd.indent - 1 } else { 0 }
        cmds.push({ indent: next_indent, mode: cmd.mode, doc: inner, })
      }
      Group(inner, should_break~) =>
        if should_break {
          cmds.push({ indent: cmd.indent, mode: Mode::Break, doc: inner, })
        } else {
          let flat_cmd : Command = {
            indent: cmd.indent,
            mode: Mode::Flat,
            doc: inner,
          }
          let rem = norm_cfg.print_width - pos
          if fits(flat_cmd, cmds, rem, !line_suffixes.is_empty()) {
            cmds.push(flat_cmd)
          } else {
            cmds.push({ indent: cmd.indent, mode: Mode::Break, doc: inner, })
          }
        }
      IfBreak(break_doc~, flat_doc~) => {
        let chosen = match cmd.mode {
          Break => break_doc
          Flat => flat_doc
        }
        cmds.push({ indent: cmd.indent, mode: cmd.mode, doc: chosen, })
      }
      LineSuffix(inner) =>
        line_suffixes.push({ indent: cmd.indent, mode: cmd.mode, doc: inner, })
      Line =>
        match cmd.mode {
          Flat => {
            out.push(" ")
            pos = pos + 1
          }
          Break =>
            if !line_suffixes.is_empty() {
              // 先刷新行尾后缀，再重新执行本次换行
              cmds.push(cmd)
              for i = line_suffixes.length() - 1; i >= 0; i = i - 1 {
                cmds.push(line_suffixes[i])
              }
              line_suffixes.clear()
            } else {
              trim_trailing_spaces(out)
              out.push("\n")
              let (ind_str, ind_width) = make_indent(cmd.indent, norm_cfg)
              if !ind_str.is_empty() {
                out.push(ind_str)
              }
              pos = ind_width
            }
        }
      SoftLine =>
        match cmd.mode {
          Flat => ()
          Break =>
            if !line_suffixes.is_empty() {
              cmds.push(cmd)
              for i = line_suffixes.length() - 1; i >= 0; i = i - 1 {
                cmds.push(line_suffixes[i])
              }
              line_suffixes.clear()
            } else {
              trim_trailing_spaces(out)
              out.push("\n")
              let (ind_str, ind_width) = make_indent(cmd.indent, norm_cfg)
              if !ind_str.is_empty() {
                out.push(ind_str)
              }
              pos = ind_width
            }
        }
      HardLine =>
        if !line_suffixes.is_empty() {
          cmds.push(cmd)
          for i = line_suffixes.length() - 1; i >= 0; i = i - 1 {
            cmds.push(line_suffixes[i])
          }
          line_suffixes.clear()
        } else {
          trim_trailing_spaces(out)
          out.push("\n")
          let (ind_str, ind_width) = make_indent(cmd.indent, norm_cfg)
          if !ind_str.is_empty() {
            out.push(ind_str)
          }
          pos = ind_width
        }
      LiteralLine =>
        if !line_suffixes.is_empty() {
          cmds.push(cmd)
          for i = line_suffixes.length() - 1; i >= 0; i = i - 1 {
            cmds.push(line_suffixes[i])
          }
          line_suffixes.clear()
        } else {
          trim_trailing_spaces(out)
          out.push("\n")
          pos = 0
        }
      Fill(parts) => {
        let len = parts.length()
        if len == 1 {
          cmds.push({ indent: cmd.indent, mode: cmd.mode, doc: parts[0], })
        } else if len >= 2 {
          let content = parts[0]
          let whitespace = parts[1]
          let content_flat : Command = {
            indent: cmd.indent,
            mode: Mode::Flat,
            doc: content,
          }
          let content_break : Command = {
            indent: cmd.indent,
            mode: Mode::Break,
            doc: content,
          }
          let rem = norm_cfg.print_width - pos
          let content_fits = fits(
            content_flat,
            [],
            rem,
            !line_suffixes.is_empty(),
          )
          if len == 2 {
            if content_fits {
              cmds.push({
                indent: cmd.indent,
                mode: Mode::Flat,
                doc: whitespace,
              })
              cmds.push(content_flat)
            } else {
              cmds.push({
                indent: cmd.indent,
                mode: Mode::Break,
                doc: whitespace,
              })
              cmds.push(content_break)
            }
          } else {
            let next_content = parts[2]
            let rest : Array[Doc] = []
            for i = 2; i < len; i = i + 1 {
              rest.push(parts[i])
            }
            let remaining_cmd : Command = {
              indent: cmd.indent,
              mode: cmd.mode,
              doc: Fill(rest),
            }
            let pair_flat : Command = {
              indent: cmd.indent,
              mode: Mode::Flat,
              doc: Concat([content, whitespace, next_content]),
            }
            if fits(pair_flat, [], rem, !line_suffixes.is_empty()) {
              cmds.push(remaining_cmd)
              cmds.push({
                indent: cmd.indent,
                mode: Mode::Flat,
                doc: whitespace,
              })
              cmds.push(content_flat)
            } else if content_fits {
              cmds.push(remaining_cmd)
              cmds.push({
                indent: cmd.indent,
                mode: Mode::Break,
                doc: whitespace,
              })
              cmds.push(content_flat)
            } else {
              cmds.push(remaining_cmd)
              cmds.push({
                indent: cmd.indent,
                mode: Mode::Break,
                doc: whitespace,
              })
              cmds.push(content_break)
            }
          }
        }
      }
    }

    // 所有普通命令执行完毕后刷新剩余的 line_suffix
    if cmds.is_empty() && !line_suffixes.is_empty() {
      for i = line_suffixes.length() - 1; i >= 0; i = i - 1 {
        cmds.push(line_suffixes[i])
      }
      line_suffixes.clear()
    }
  }

  let sb = StringBuilder::StringBuilder()
  for chunk in out {
    sb.write_string(chunk)
  }
  sb.to_string()
}

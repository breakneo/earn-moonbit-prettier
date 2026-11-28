///|
/// 面向浏览器 JS / WASM-GC 宿主导出的统一格式化接口
/// 返回格式：成功为 `OK:<formatted>`，失败为 `ERR:<diagnostic>`
#export_name("format_code")
pub fn format_code(
  source : String,
  parser : String,
  print_width : Int32,
  tab_width : Int32,
  single_quote : Bool,
  semi : Bool,
) -> String {
  let opts : @prettier.FormatOptions = {
    ..@prettier.FormatOptions::default(),
    print_width,
    tab_width,
    single_quote,
    semi,
  }
  let res = Ok(@prettier.format_by_name(source, parser, options=opts)) catch {
    err => Err(err.to_string())
  }
  match res {
    Ok(formatted) => "OK:" + formatted
    Err(msg) => "ERR:" + msg
  }
}

///|
/// 导出检查接口：判断输入源码是否已符合默认格式
#export_name("check_code")
pub fn check_code(source : String, parser : String) -> Bool {
  match @prettier.infer_language(parser) {
    None => false
    Some(lang) => @prettier.check(source, lang) catch { _ => false }
  }
}

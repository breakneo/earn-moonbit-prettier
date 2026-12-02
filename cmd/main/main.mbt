///|
fn parse_positive_int32(s : String) -> Int32? {
  let chars = s.iter().collect()
  if chars.is_empty() {
    return None
  }
  let mut val : Int32 = 0
  for c in chars {
    if !c.is_ascii_digit() {
      return None
    }
    val = val * 10 + (c.to_int() - '0'.to_int())
  }
  if val > 0 {
    Some(val)
  } else {
    None
  }
}

///|
fn print_help() -> Unit {
  println(
    "moon_prettier v" +
    @prettier.version() +
    " — Prettier-compatible formatter in pure MoonBit",
  )
  println("")
  println("Usage:")
  println("  moon_prettier [options] [file]")
  println("")
  println("Options:")
  println(
    "  --parser <json|jsonc|css|html|js|ts|markdown>  Override parser (auto-inferred from filename)",
  )
  println(
    "  --print-width <n>                         Line width limit (default: 80)",
  )
  println(
    "  --tab-width <n>                           Spaces per indent level (default: 2)",
  )
  println(
    "  --use-tabs                                Indent with tabs instead of spaces",
  )
  println(
    "  --single-quote                            Use single quotes instead of double quotes",
  )
  println(
    "  --no-semi                                 Omit semicolons in JS/TS",
  )
  println(
    "  --trailing-comma <none|es5|all>           Trailing comma strategy (default: es5)",
  )
  println(
    "  --check                                   Check formatting without printing output",
  )
  println("  --write, -w                               Format file in-place")
  println("  --version, -v                             Print version")
  println(
    "  --help, -h                                Print this help (exit: 0=ok, 1=style diff, 2=error)",
  )
}

///|
async fn main {
  let args = @env.args()
  let mut parser_name : String? = None
  let mut file_path : String? = None
  let mut check_only = false
  let mut write_in_place = false
  let mut opts = @prettier.FormatOptions::default()

  let mut i = 1
  while i < args.length() {
    let arg = args[i]
    match arg {
      "--help" | "-h" => {
        print_help()
        return
      }
      "--version" | "-v" => {
        println(@prettier.version())
        return
      }
      "--use-tabs" => opts = { ..opts, use_tabs: true, }
      "--single-quote" => opts = { ..opts, single_quote: true, }
      "--no-semi" => opts = { ..opts, semi: false, }
      "--check" => check_only = true
      "--write" | "-w" => write_in_place = true
      "--parser" =>
        if i + 1 < args.length() {
          i = i + 1
          parser_name = Some(args[i])
        } else {
          println("Error: --parser requires a value")
          @env.exit(2)
        }
      "--print-width" =>
        if i + 1 < args.length() {
          i = i + 1
          match parse_positive_int32(args[i]) {
            Some(w) => opts = { ..opts, print_width: w, }
            None => {
              println("Error: invalid --print-width value: " + args[i])
              @env.exit(2)
            }
          }
        }
      "--tab-width" =>
        if i + 1 < args.length() {
          i = i + 1
          match parse_positive_int32(args[i]) {
            Some(tw) => opts = { ..opts, tab_width: tw, }
            None => {
              println("Error: invalid --tab-width value: " + args[i])
              @env.exit(2)
            }
          }
        }
      "--trailing-comma" =>
        if i + 1 < args.length() {
          i = i + 1
          let tc = match args[i].to_lower() {
            "none" => @prettier.TrailingComma::None
            "es5" => @prettier.TrailingComma::Es5
            "all" => @prettier.TrailingComma::All
            other => {
              println("Error: invalid --trailing-comma: " + other)
              @env.exit(2)
            }
          }
          opts = { ..opts, trailing_comma: tc, }
        }
      _ => file_path = Some(arg)
    }
    i = i + 1
  }

  let source = match file_path {
    Some(p) =>
      @fs.read_text(p) catch {
        _ => {
          println("Error reading file: " + p)
          @env.exit(2)
        }
      }
    None =>
      @stdio.stdin.text.read_all() catch {
        _ => {
          println("Error reading stdin")
          @env.exit(2)
        }
      }
  }

  let lang_hint = match parser_name {
    Some(p) => p
    None =>
      match file_path {
        Some(f) => f
        None => "js"
      }
  }

  let formatted = @prettier.format_by_name(source, lang_hint, options=opts) catch {
    err => {
      println(err.to_string())
      @env.exit(2)
    }
  }

  if check_only {
    if formatted == source {
      @env.exit(0)
    } else {
      println("Code style issues found.")
      @env.exit(1)
    }
  } else if write_in_place {
    match file_path {
      Some(p) =>
        @fs.write_text(p, formatted) catch {
          _ => {
            println("Error writing file: " + p)
            @env.exit(2)
          }
        }
      None => println("Error: --write requires a file path")
    }
  } else {
    @stdio.stdout.text.write(formatted) catch {
      _ => @env.exit(2)
    }
  }
}

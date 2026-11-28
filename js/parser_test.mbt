///|
test "parse_js parses imports, TypeScript interfaces, async functions and arrows" {
  let src =
    #|import React, { useState, useMemo as memo } from "react";
    #|export interface User { id: number; name?: string; }
    #|export async function fetchUser(id: number): Promise<User> {
    #|  const url = `https://api.example.com/users/${id}`;
    #|  const mapper = (x: number) => ({ id: x, ok: x > 0 ? true : false });
    #|  return await fetch(url).then(mapper);
    #|}
  let prog = @js.parse_js(src)
  assert_eq(prog.stmts.length(), 3)
  match prog.stmts[1] {
    ExportNamed(InterfaceDecl(name~, fields~)) => {
      assert_eq(name, "User")
      assert_eq(fields.length(), 2)
      assert_eq(fields[1].optional, true)
    }
    _ => fail("expected ExportNamed InterfaceDecl")
  }
}

///|
test "parse_js preserves operator precedence and reports syntax errors" {
  let prog = @js.parse_js("const total = 1 + 2 * 3;")
  match prog.stmts[0] {
    VarDecl(
      init=Some(Binary(op="+", left=NumberLit("1"), right=Binary(op="*", ..))),
      ..
    ) => ()
    _ => fail("expected 1 + (2 * 3) precedence")
  }
  let bad = Ok(@js.parse_js("const x = \"unterminated")) catch { e => Err(e) }
  assert_true(bad is Err(_))
}

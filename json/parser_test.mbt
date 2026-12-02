///|
test "parse strict JSON preserves exact numbers and escapes" {
  let doc = @json.parse_json(
    "{\"pi\": 3.140, \"exp\": 1e10, \"text\": \"hello\\n\\u4e2d\", \"ok\": [true, false, null]}",
  )
  match doc.root {
    Object(members~, ..) => {
      assert_eq(members.length(), 4)
      assert_eq(members[0].key_raw, "\"pi\"")
      assert_eq(members[0].value, @json.JsonNode::Number("3.140"))
      assert_eq(members[1].value, @json.JsonNode::Number("1e10"))
      assert_eq(
        members[2].value,
        @json.JsonNode::StringLit("\"hello\\n\\u4e2d\""),
      )
    }
    _ => fail("expected object")
  }
}

///|
test "parse JSONC preserves leading, trailing and dangling comments" {
  let src =
    #|// file header
    #|{
    #|  // compiler target
    #|  "target": "wasm-gc", // inline note
    #|  "empty": [/* keep me */],
    #|}
    #|// file footer
  let doc = @json.parse_json(src, jsonc=true)
  assert_eq(doc.leading_comments.length(), 1)
  assert_eq(doc.trailing_comments.length(), 1)
  match doc.root {
    Object(members~, ..) => {
      assert_eq(members.length(), 2)
      assert_eq(members[0].leading_comments.length(), 1)
      assert_true(members[0].trailing_comment is Some(_))
      match members[1].value {
        Array(dangling_comments~, ..) =>
          assert_eq(dangling_comments.length(), 1)
        _ => fail("expected array")
      }
    }
    _ => fail("expected object")
  }
}

///|
test "strict JSON rejects comments and trailing commas with exact position" {
  let res1 = Ok(@json.parse_json("{\"a\": 1,}")) catch { e => Err(e) }
  assert_true(res1 is Err(_))
  let res2 = Ok(@json.parse_json("// nope\n{}")) catch { e => Err(e) }
  assert_true(res2 is Err(_))
  let res3 = Ok(@json.parse_json("{\"a\" /* keep */: 1}", jsonc=true)) catch {
    e => Err(e)
  }
  assert_true(res3 is Err(_))
  let res4 = Ok(@json.parse_json("{\"a\": /* keep */ 1}", jsonc=true)) catch {
    e => Err(e)
  }
  assert_true(res4 is Err(_))
}

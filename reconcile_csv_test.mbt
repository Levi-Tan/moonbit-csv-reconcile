///|
test "split transactions, refunds, and differences use exact cents" {
  let expected =
    #|order_id,amount
    #|A,0.30
    #|B,10.25
    #|C,0
    #|D,-2.00
    #|
  let actual =
    #|amount,order_id,note
    #|0.10,A,first split
    #|0.2,A,second split
    #|10,B,partial
    #|5,E,unmatched
    #|-2,D,refund
    #|
  let report =
    #|status,order_id,expected_amount,actual_amount,difference,source,record,message
    #|matched,A,0.30,0.30,0.00,,,
    #|mismatch,B,10.25,10.00,-0.25,,,
    #|missing_actual,C,0.00,,,,,
    #|matched,D,-2.00,-2.00,0.00,,,
    #|missing_expected,E,,5.00,,,,
    #|
  assert_eq(@reconcile_csv.reconcile(expected, actual), Ok(report))
}

///|
test "invalid values and ragged rows are visible in the report" {
  let expected =
    #|order_id,amount
    #|A
    #|,1
    #|B,1.005
    #|C,10000000000
    #|
  let report =
    #|status,order_id,expected_amount,actual_amount,difference,source,record,message
    #|invalid,,,,,expected,2,wrong column count
    #|invalid,,,,,expected,3,empty order_id
    #|invalid,B,,,,expected,4,invalid amount
    #|invalid,C,,,,expected,5,invalid amount
    #|
  assert_eq(@reconcile_csv.reconcile(expected, "order_id,amount\n"), Ok(report))
}

///|
test "UTF-8 BOM, CRLF, and quoted IDs survive CSV serialization" {
  let expected = "\u{FEFF}order_id,amount\r\n\"上海,\"\"一\"\"\",1\r\n"
  let actual = "order_id,amount\n\"上海,\"\"一\"\"\",1.00\n"
  let report =
    #|status,order_id,expected_amount,actual_amount,difference,source,record,message
    #|matched,"上海,""一""",1.00,1.00,0.00,,,
    #|
  assert_eq(@reconcile_csv.reconcile(expected, actual), Ok(report))
}

///|
test "embedded newlines do not change logical record numbers" {
  let expected = "order_id,amount,note\nA,1,\"line 1\nline 2\"\nB,broken,x\n"
  let report =
    #|status,order_id,expected_amount,actual_amount,difference,source,record,message
    #|missing_actual,A,1.00,,,,,
    #|invalid,B,,,,expected,3,invalid amount
    #|
  assert_eq(@reconcile_csv.reconcile(expected, "order_id,amount\n"), Ok(report))
}

///|
test "formula-like identifiers are neutralized in the output" {
  let input = "order_id,amount\n=1+2,1\n"
  let report =
    #|status,order_id,expected_amount,actual_amount,difference,source,record,message
    #|matched,'=1+2,1.00,1.00,0.00,,,
    #|
  assert_eq(@reconcile_csv.reconcile(input, input), Ok(report))
}

///|
test "missing and duplicate headers identify the affected statement" {
  let valid = "order_id,amount\n"
  assert_eq(
    @reconcile_csv.reconcile("order_id,total\n", valid),
    Err("expected: missing column 'amount'"),
  )
  assert_eq(
    @reconcile_csv.reconcile(valid, "order_id,amount,amount\n"),
    Err("actual: duplicate column 'amount'"),
  )
}

///|
test "unclosed quotes and trailing characters outside quotes are rejected" {
  let valid = "order_id,amount\n"
  assert_eq(
    @reconcile_csv.reconcile(valid, "order_id,amount\n\"A,2\nB,3\n"),
    Err("actual: malformed CSV quoting"),
  )
  assert_eq(
    @reconcile_csv.reconcile(valid, "order_id,amount\n\"A\"B,2\n"),
    Err("actual: malformed CSV quoting"),
  )
}

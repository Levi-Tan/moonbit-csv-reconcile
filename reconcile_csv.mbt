///|
priv struct Ledger {
  totals : Map[String, Int64]
  invalid : Array[Array[String]]
}

///|
fn parse_amount(text : String) -> Int64? {
  let trimmed = text.trim().to_owned()
  let sign : Int64 = if trimmed.has_prefix("-") { -1L } else { 1L }
  let amount = match trimmed.strip_prefix("-") {
    Some(rest) => rest
    None => trimmed.strip_prefix("+").unwrap_or(trimmed[:])
  }
  let mut whole_digits = 0
  let mut fraction_digits = 0
  let mut decimal = false
  let mut value = 0L
  for ch in amount.iter() {
    if ch == '.' && !decimal {
      decimal = true
      continue
    }
    if ch < '0' || ch > '9' {
      return None
    }
    if decimal {
      fraction_digits += 1
    } else {
      whole_digits += 1
    }
    if whole_digits > 10 || fraction_digits > 2 {
      return None
    }
    value = value * 10L + (ch.to_int() - '0'.to_int()).to_int64()
  }
  if whole_digits == 0 || (decimal && fraction_digits == 0) {
    return None
  }
  // Pad the amount to two decimal places without floating-point arithmetic.
  for digit = fraction_digits; digit < 2; digit = digit + 1 {
    value *= 10L
  }
  Some(value * sign)
}

///|
fn format_amount(cents : Int64) -> String {
  let sign = if cents < 0L { "-" } else { "" }
  let magnitude = if cents < 0L { -cents } else { cents }
  let fraction = magnitude % 100L
  let pad = if fraction < 10L { "0" } else { "" }
  "\{sign}\{magnitude / 100L}.\{pad}\{fraction}"
}

///|
fn find_column(header : Array[String], name : String) -> Result[Int32, String] {
  let mut index = -1
  for i, cell in header {
    if cell.trim() == name {
      if index >= 0 {
        return Err("duplicate column '\{name}'")
      }
      index = i
    }
  }
  if index < 0 {
    Err("missing column '\{name}'")
  } else {
    Ok(index)
  }
}

///|
priv enum CsvField {
  Start
  Unquoted
  Quoted
  AfterQuote
}

///|
// NyaCSV accepts some broken quoting. Check the field boundaries before
// parsing so that a misplaced quote cannot silently change a financial row.
fn has_valid_quoting(text : String) -> Bool {
  let mut field = Start
  for ch in text.iter() {
    field = match (field, ch) {
      (Quoted, '"') => AfterQuote
      (Quoted, _) => Quoted
      (AfterQuote, '"') => Quoted
      (_, ',' | '\n' | '\r') => Start
      (Start, '"') => Quoted
      (AfterQuote, _) | (Unquoted, '"') => return false
      (_, _) => Unquoted
    }
  }
  match field {
    Quoted => false
    _ => true
  }
}

///|
fn parse_ledger(text : String, source : String) -> Result[Ledger, String] {
  let input = text.strip_prefix("\u{FEFF}").unwrap_or(text[:]).to_owned()
  if !has_valid_quoting(input) {
    return Err("\{source}: malformed CSV quoting")
  }
  let csv = @csv.CSV::parse_string(input, options={
    delimiter: ',',
    quote_char: '"',
    allow_newlines_in_quotes: true,
    skip_empty_lines: false,
    trim_spaces: false,
  })
  let header = csv.header()
  let id_column = match find_column(header, "order_id") {
    Ok(column) => column
    Err(error) => return Err("\{source}: \{error}")
  }
  let amount_column = match find_column(header, "amount") {
    Ok(column) => column
    Err(error) => return Err("\{source}: \{error}")
  }
  let records = csv.data()
  if records.length() > 1_000_000 {
    return Err("\{source}: at most 1,000,000 records are supported")
  }
  let ledger = { totals: {}, invalid: [], }
  for index, row in records {
    let record = (index + 2).to_string()
    if row.length() != header.length() {
      ledger.invalid.push([
        "invalid", "", "", "", "", source, record, "wrong column count",
      ])
      continue
    }
    let id = row[id_column].trim().to_owned()
    if id.is_empty() {
      ledger.invalid.push([
        "invalid", "", "", "", "", source, record, "empty order_id",
      ])
      continue
    }
    match parse_amount(row[amount_column]) {
      None =>
        ledger.invalid.push([
          "invalid",
          spreadsheet_id(id),
          "",
          "",
          "",
          source,
          record,
          "invalid amount",
        ])
      Some(cents) =>
        ledger.totals[id] = ledger.totals.get_or_default(id, 0L) + cents
    }
  }
  Ok(ledger)
}

///|
fn spreadsheet_id(id : String) -> String {
  match id.get_char(0) {
    Some(
      '='
      | '+'
      | '-'
      | '@'
      | '\u{FF1D}'
      | '\u{FF0B}'
      | '\u{FF0D}'
      | '\u{FF20}',
    ) => "'" + id
    _ => id
  }
}

///|
/// Match two exports. The amounts must have the same currency and two
/// decimal places or fewer. Report differences as actual minus expected.
pub fn reconcile(expected : String, actual : String) -> Result[String, String] {
  let left = match parse_ledger(expected, "expected") {
    Ok(ledger) => ledger
    Err(error) => return Err(error)
  }
  let right = match parse_ledger(actual, "actual") {
    Ok(ledger) => ledger
    Err(error) => return Err(error)
  }
  let ids = left.totals.keys().collect()
  for id in right.totals.keys() {
    if !left.totals.contains(id) {
      ids.push(id)
    }
  }
  ids.sort()
  let rows : Array[Array[String]] = [
    [
      "status", "order_id", "expected_amount", "actual_amount", "difference", "source",
      "record", "message",
    ],
  ]
  for id in ids {
    let (status, expected, actual, difference) = match
      (left.totals.get(id), right.totals.get(id)) {
      (Some(left_amount), Some(right_amount)) => {
        let difference = right_amount - left_amount
        let status = if difference == 0L { "matched" } else { "mismatch" }
        (
          status,
          format_amount(left_amount),
          format_amount(right_amount),
          format_amount(difference),
        )
      }
      (Some(amount), None) => ("missing_actual", format_amount(amount), "", "")
      (None, Some(amount)) =>
        ("missing_expected", "", format_amount(amount), "")
      (None, None) => continue
    }
    rows.push([
      status,
      spreadsheet_id(id),
      expected,
      actual,
      difference,
      "",
      "",
      "",
    ])
  }
  rows.append(left.invalid)
  rows.append(right.invalid)
  Ok(@csv.CSV::from_array(rows).to_string())
}

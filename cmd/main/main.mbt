///|
extern "js" fn cli_args() -> FixedArray[String] =
  #|() => process.argv.slice(2)

///|
extern "js" fn read_csv(path : String) -> String =
  #|(path) => {
  #|  try {
  #|    const contents = process.getBuiltinModule('node:fs').readFileSync(path);
  #|    return new TextDecoder('utf-8', { fatal: true }).decode(contents);
  #|  } catch (error) {
  #|    console.error('Cannot read ' + JSON.stringify(path) + ': ' + error.message);
  #|    process.exit(2);
  #|  }
  #|}

///|
extern "js" fn write_report(path : String, report : String) -> Unit =
  #|(path, report) => {
  #|  try {
  #|    process.getBuiltinModule('node:fs').writeFileSync(path, report, { flag: 'wx' });
  #|  } catch (error) {
  #|    console.error('Cannot create ' + JSON.stringify(path) + ': ' + error.message);
  #|    process.exitCode = 2;
  #|  }
  #|}

///|
extern "js" fn fail(message : String) -> Unit =
  #|(message) => {
  #|  console.error(message);
  #|  process.exitCode = 2;
  #|}

///|
fn main {
  let args = cli_args()
  match args {
    [expected, actual, report] =>
      match @lib.reconcile(read_csv(expected), read_csv(actual)) {
        Ok(csv) => write_report(report, csv)
        Err(error) => fail(error)
      }
    ["--help"] =>
      println(
        "Usage: moon run cmd/main -- EXPECTED.csv ACTUAL.csv NEW_REPORT.csv",
      )
    _ =>
      fail("Usage: moon run cmd/main -- EXPECTED.csv ACTUAL.csv NEW_REPORT.csv")
  }
}

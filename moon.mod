// Learn more about moon.mod configuration:
// https://docs.moonbitlang.com/en/latest/toolchain/moon/module.html
//
// To add a dependency, run this command in your terminal:
//   moon add moonbitlang/x
//
// Or manually declare it in `import`, for example:
// import {
//   "moonbitlang/x@0.4.6",
// }

name = "local/reconcile_csv"

version = "0.1.0"

readme = "README.md"

repository = "https://github.com/Levi-Tan/moonbit-csv-reconcile"

license = "Apache-2.0"

keywords = [ ]

preferred_target = "js"

description = "Match two transaction exports by order ID and report differences."

import {
  "moonbit-community/NyaCSV@0.3.4",
}

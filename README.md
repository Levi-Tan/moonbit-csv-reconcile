# MoonBit CSV 订单对账

将两份订单明细按订单号核对，生成可用 Excel 或脚本查看的差异清单。适合把平台订单导出和收款明细做第一轮匹配。程序在本机运行。

## 运行示例

安装 [MoonBit 工具链](https://docs.moonbitlang.com/en/stable/toolchain/) 和 [Node.js](https://nodejs.org/) 22 或以上版本。在项目根目录运行：

```sh
moon check --deny-warn
moon test --target all
moon run cmd/main -- examples/expected.csv examples/actual.csv report.csv
```

[示例输入](examples/)包含拆分付款、退款、一笔少付和两边单独出现的记录。[参考报告](examples/example-report.csv)展示完整输出。输出路径必须是新文件。

如果下载的是带编译产物的 ZIP，可直接运行 `node reconcile-csv-cli.mjs examples/expected.csv examples/actual.csv report.csv`。

## 输入约定

- 两份表先导出为逗号分隔的 UTF-8 CSV。支持 UTF-8 BOM、CRLF 和带引号的字段。列名需要包含各一个 `order_id` 和 `amount`，次序可不同。
- 订单号按文本比较，只去掉首尾空白。相同订单号的有效金额在各自文件内分别相加，适用于拆分付款和退款。
- 两边必须使用同一币种。金额允许正负号、最多 10 位整数和 2 位小数。支持每份导出最多 100 万条记录。
- 文件损坏、引号格式不合法或必需列异常时直接报错。空订单号、列数不一致和非法金额会列入 `invalid`，这些记录不会计入金额，同一订单上的其他有效行仍然参与核对。验收前应先复核 `invalid`。

## 读取报告

| 状态 | 含义 |
| --- | --- |
| `matched` | 双方都有记录且金额一致 |
| `mismatch` | 双方都有记录但金额不同，差额等于实际减预期 |
| `missing_actual` | 只在预期表找到 |
| `missing_expected` | 只在实际表找到 |
| `invalid` | 该行无法参与核对，报告包含来源、记录编号和原因 |

记录编号从表头算第 1 条，带换行的引号字段仍然属于同一条记录。Excel 导入时建议将订单号设为文本以保留前导零。输出会在类似公式的订单号前加单引号，避免表格软件执行它们。

## 实现与验证

MoonBit 负责金额校验、整数分累加、匹配、差额和报表生成。JavaScript FFI 只接收命令行参数和处理本地文件。CSV 解析和序列化使用 [NyaCSV 0.3.4](https://github.com/moonbit-community/NyaCSV)，许可证为 Apache-2.0。依赖初次构建时下载。

示例数据为人工构造。项目使用 AI 辅助实现和编写测试。源代码使用 [Apache-2.0](LICENSE)。

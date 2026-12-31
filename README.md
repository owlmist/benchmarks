# OwlMist Benchmarks

Reproducible benchmarks behind the technical articles on [owlmist.com](https://www.owlmist.com/en).

| Benchmark | Question | Result | Article |
| --- | --- | --- | --- |
| [uuid-v4-vs-v7](uuid-v4-vs-v7) | How do random and time-ordered UUIDs affect a PostgreSQL primary key? | Adding 10 million rows took 8 to 18 times as long with v4 keys | [Read](https://www.owlmist.com/en/uuid-v4-or-v7) |

## Quick start

```sh
git clone https://github.com/owlmist/benchmarks.git
cd benchmarks/uuid-v4-vs-v7
./run.sh quick
```

You need Bash and Docker or Podman. Every benchmark runs in a disposable container. The quick run takes about a minute and only checks the setup; run `./run.sh` for the full benchmark.

## Structure

Each directory holds one benchmark:

| Path | Contents |
| --- | --- |
| `README.md` | Results, method and limitations |
| `run.sh` | Runs the benchmark and writes to `out/` |
| `test.sh` | Does a quick run and checks its output |
| `sql/` | SQL for the setup, the tests and the report |
| `results/` | Raw results and test environment of each published session |
| `assets/` | Charts shown in the README |

## Contributing

Corrections and results from other hardware are welcome. Please open an issue with the contents of the `out` directory.

## License

[MIT](LICENSE)

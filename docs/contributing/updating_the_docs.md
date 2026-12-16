.. title:: Updating the Docs

The book uses [Nim-flavored Markdown](https://nim-lang.org/docs/markdown_rst.html). `docs/SUMMARY.md` defines its navigation. Start each page with `.. title::` and keep each chapter focused on one task.

## Build and check

From the repository root, install the example dependencies and build with Nim 2.4.4, the version pinned in the documentation workflow:

```sh
nimble install -y --depsOnly toml_serialization json_serialization unittest2
nimble examples
nimble docs
```

Open `htmldocs/index.html`. The `docs` task removes `htmldocs`, generates API documentation, builds the book's cross-reference index, then renders the book. Its component tasks are `apidocs`, `bookIndex`, and `book`.

Nim 2.4.2 warns that the API links in `SUMMARY.md` have no source under `docs/api`. Those links target generated files under `htmldocs/api`; check the rendered targets rather than adding duplicate sources.

The library supports Nim 2.2.10 and newer; building this book also requires a compiler with the `nim book` command. The docs workflow publishes `htmldocs` through the shared Nimbus documentation workflow on pushes to `master`. The test CI verifies the runnable examples.

## Include runnable source

Put runnable programs and their input files in `examples/`. Commands in the usage chapters run from the repository root. `examples/config.nims` adds the package root to Nim's import search path relative to the example's directory, so examples use the local source without extra command-line flags. `nimble examples` compiles and checks them.

Include source rather than copying it into prose:

```text
.. include:: ../../examples/hello.nim
  :code:
```

For part of a larger example, add unique comment markers and select the range with `:start-after:` and `:end-before:`. Update `tests/test_examples.nim` with meaningful output checks for each new program; `nimble examples` compiles all example programs and runs those checks.

Commands and their output may be written directly in a page. Example Nim code must come from an include.

## API links

Use `.. importdoc:: ../api/confutils/defs.nim` from a page one directory below `docs/` to import symbol documentation, then link with a bracketed symbol name. Import paths are relative to the rendered page in `htmldocs`; include paths are relative to the source page. Adjust both when moving chapters. Use explicit HTML links for chapter references, as in `[Options](../sources/cli/options.html)`. Keep Markdown source paths in `SUMMARY.md` and rendered HTML paths in prose links.

Document pragma behavior in `confutils/defs.nim` so it appears in the API reference. Use `.. note::`, `.. important::`, or `.. warning::` for information that needs emphasis.

# Changes to harper-core

`harper-core/` is [harper-core](https://github.com/Automattic/harper) 3.2.0 from crates.io (Apache 2.0, see
`harper-core/LICENSE`), with one change in `src/spell/fst_dictionary.rs`:

- The curated dictionary is moved into the FST dictionary instead of cloned, so only one copy stays
  in memory. The app went from about 160 MB to 92 MB.

Both spots are marked `OpenCorrect patch`.

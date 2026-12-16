# indexmap

Insertion-order hash map (`IndexMap`) and set (`IndexSet`) for Vertex, after
Rust's [indexmap](https://github.com/indexmap-rs/indexmap).

- `IndexMap<K, V>` keeps entries in insertion order while providing `O(1)`
  key lookup, `swapRemove`, `shiftRemove`, `entry` (`Occupied`/`Vacant`),
  `sortKeys`, `retain`, `append`, and `Index`/`IndexMut`.
- `IndexSet<T>` keeps unique elements in insertion order.

## License

[MIT](LICENSE). Inspired by Rust's `indexmap`, by bluss, Josh Stone, and its
contributors, which is offered under MIT or Apache 2.0 and used here under MIT.

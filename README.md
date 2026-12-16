# indexmap

Insertion-order-preserving hash collections (`IndexMap<K, V>` and `IndexSet<T>`) for Vertex. Provides O(1) average-case lookups, predictable iteration in insertion order, and positional access by integer index.

## Installation

Add `indexmap` to your `vs.mod`:

```text
require indexmap git https://github.com/vertex-language/indexmap
```

Or with the CLI:

```bash
vertex add indexmap --git https://github.com/vertex-language/indexmap
```

## Examples

### Insertion-Ordered Maps and Positional Lookup

Updating an existing key keeps its original position; `getIndex`, `first`, and `last` access entries directly by index:

```vertex
import { IndexMap } from "indexmap"

func main() {
    var headers: IndexMap<string, string> = IndexMap.new()
    headers.insert("host".toString(), "example.com".toString())
    headers.insert("accept".toString(), "application/json".toString())
    headers.insert("user-agent".toString(), "vertex".toString())

    // Updating an existing key preserves its position.
    headers.insert("accept".toString(), "*/*".toString())

    for (k, v) in headers.iter() {
        println("{k}: {v}")
    }

    if let Some((k, v)) = headers.getIndex(1) {
        println("second entry -> {k}: {v}")
    }
}
```

### Removal Modes and Sorting

Choose `swapRemove` for O(1) removal (swapping the last element into the gap) or `shiftRemove` to preserve the relative order of all remaining entries:

```vertex
import { IndexMap } from "indexmap"

func main() {
    var scores: IndexMap<string, int32> = IndexMap.new()
    scores.insert("charlie".toString(), 30)
    scores.insert("alice".toString(), 10)
    scores.insert("bob".toString(), 20)

    // Remove while keeping remaining insertion order intact.
    let _ = scores.shiftRemove("alice")

    // Sort entries in place by key.
    scores.sortKeys()
    for (name, score) in scores.iter() {
        println("{name} = {score}")
    }
}
```

### Insertion-Ordered Sets (`IndexSet`)

`IndexSet<T>` deduplicates values while keeping the order in which each value was first inserted:

```vertex
import { IndexSet } from "indexmap"

func main() {
    var tags: IndexSet<string> = IndexSet.new()
    tags.insert("ml".toString())
    tags.insert("vertex".toString())
    tags.insert("ml".toString()) // already present, ignored

    assertEq(tags.len(), 2)
    assert(tags.contains("vertex"))
    for tag in tags.iter() {
        println("{tag}")
    }
}
```

## License

MIT — see [LICENSE](LICENSE).

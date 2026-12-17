# indexmap

Insertion-order-preserving hash collections (`IndexMap<K, V>` and `IndexSet<T>`) for [Vertex](https://github.com/vertex-language/vertex), with O(1) average-case lookups and positional access by integer index.

## Installation

Install [Vertex](https://github.com/vertex-language/vertex) if you haven't yet:

```bash
# Linux and macOS
curl -fsSL https://vertex-language.github.io/install.sh | sh
```

```powershell
# Windows (PowerShell)
irm https://vertex-language.github.io/install.ps1 | iex
```

Then add `indexmap` to your module:

```bash
vertex add indexmap
```

## Usage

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

Or add `indexmap` manually in `vs.mod`:

```pkl
deps {
    indexmap = "*"
}
```

### Removal Modes and Sorting

Use `swapRemove` for O(1) removal (swapping the last entry into the gap) or `shiftRemove` to preserve the order of all remaining entries:

```vertex
import { IndexMap } from "indexmap"

func main() {
    var scores: IndexMap<string, int32> = IndexMap.new()
    scores.insert("charlie".toString(), 30)
    scores.insert("alice".toString(), 10)
    scores.insert("bob".toString(), 20)

    let _ = scores.shiftRemove("alice")
    scores.sortKeys()

    for (name, score) in scores.iter() {
        println("{name} = {score}")
    }
}
```

### Insertion-Ordered Sets

`IndexSet<T>` deduplicates values while preserving the order in which each value was first inserted:

```vertex
import { IndexSet } from "indexmap"

func main() {
    var tags: IndexSet<string> = IndexSet.new()
    tags.insert("ml".toString())
    tags.insert("vertex".toString())
    tags.insert("ml".toString())

    assertEq(tags.len(), 2)
    assert(tags.contains("vertex"))
    for tag in tags.iter() {
        println("{tag}")
    }
}
```

## Testing

```bash
vertex test
```

## License

MIT — see [LICENSE](LICENSE).

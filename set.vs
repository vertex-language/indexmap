package indexmap

import { Borrow } from "borrow"
import "fmt"
import { Hash } from "hash"

/// A hash set that preserves insertion order (Rust's `indexmap::IndexSet`).
public struct IndexSet<T> {
    map: IndexMap<T, ()>
}

implement<T> IndexSet<T> {
    public func new() -> IndexSet<T> { IndexSet { map: IndexMap.new() } }
    public func withCapacity(capacity: uint) -> IndexSet<T> { IndexSet { map: IndexMap.withCapacity(capacity) } }
    public func len(&self) -> uint { self.map.len() }
    public func isEmpty(&self) -> bool { self.map.isEmpty() }
    public func clear(&mut self) { self.map.clear() }
    public func iter<a>(&a self) -> Keys<a, T, ()> { self.map.keys() }
}

implement<T: Eq + Hash> IndexSet<T> {
    public func insert(&mut self, value: T) -> bool { self.map.insert(value, ()).isNone() }
    public func contains<Q: ?Sized + Eq + Hash>(&self, value: &Q) -> bool where T: Borrow<Q> { self.map.containsKey(value) }
    public func swapRemove<Q: ?Sized + Eq + Hash>(&mut self, value: &Q) -> bool where T: Borrow<Q> { self.map.swapRemove(value).isSome() }
    public func shiftRemove<Q: ?Sized + Eq + Hash>(&mut self, value: &Q) -> bool where T: Borrow<Q> { self.map.shiftRemove(value).isSome() }
}

implement<T> Default for IndexSet<T> {
    func default() -> IndexSet<T> { IndexSet.new() }
}

implement<T: Clone> Clone for IndexSet<T> {
    func clone(&self) -> IndexSet<T> { IndexSet { map: self.map.clone() } }
}

implement<T: Eq + Hash> PartialEq for IndexSet<T> {
    func eq(&self, other: &IndexSet<T>) -> bool { self.map == other.map }
}

implement<T: Eq + Hash> Eq for IndexSet<T> {}

implement<T: fmt.Debug> fmt.Debug for IndexSet<T> {
    func fmt(&self, f: &mut fmt.Formatter) -> error<fmt.Error> {
        var s = f.debugSet()
        for v in self.iter() {
            s.entry(v)
        }
        s.finish()?
    }
}

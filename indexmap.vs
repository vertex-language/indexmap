/// A hash table that preserves insertion order (Rust's `indexmap::IndexMap`).
package indexmap

import { Borrow } from "borrow"
import { Ordering } from "cmp"
import "fmt"
import { FnvHasher, Hash, Hasher } from "hash"
import { Extend } from "iter"
import { Index, IndexMut } from "ops"
import { replace } from "mem"
import { Iter as SliceIter, IterMut as SliceIterMut } from "slice"

@derive(Clone)
struct Bucket<K, V> {
    hash: uint64
    key: K
    value: V
}

/// Slot state in the open-addressing index table.
/// `EMPTY` = unused, `TOMBSTONE` = deleted, otherwise `slot - 2` is the index in `entries`.
const EMPTY: uint = 0
const TOMBSTONE: uint = 1

func hashKey<Q: ?Sized + Hash>(key: &Q) -> uint64 {
    var h = FnvHasher.new()
    key.hash(&mut h)
    h.finish()
}

/// A hash map whose iteration order is the order in which keys were inserted.
public struct IndexMap<K, V> {
    entries: Vec<Bucket<K, V>>
    indices: Vec<uint>
    used: uint
}

implement<K, V> IndexMap<K, V> {
    /// An empty map.
    public func new() -> IndexMap<K, V> {
        IndexMap { entries: Vec.new(), indices: Vec.new(), used: 0 }
    }

    /// An empty map with room for at least `capacity` entries.
    public func withCapacity(capacity: uint) -> IndexMap<K, V> {
        if capacity == 0 {
            return IndexMap.new()
        }
        var tableSize: uint = 8
        while tableSize < capacity * 2 {
            tableSize *= 2
        }
        var indices: Vec<uint> = Vec.withCapacity(tableSize)
        var i: uint = 0
        while i < tableSize {
            indices.push(EMPTY)
            i += 1
        }
        IndexMap {
            entries: Vec.withCapacity(capacity),
            indices,
            used: 0
        }
    }

    public func len(&self) -> uint { self.entries.len() }
    public func isEmpty(&self) -> bool { self.entries.isEmpty() }
    public func capacity(&self) -> uint { self.entries.capacity() }

    public func clear(&mut self) {
        self.entries.clear()
        for slot in self.indices.iterMut() {
            *slot = EMPTY
        }
        self.used = 0
    }

    /// The entry at position `index`.
    public func getIndex<a>(&a self, index: uint) -> Option<(&a K, &a V)> {
        self.entries.get(index).map(func(b) { (&b.key, &b.value) })
    }

    /// The entry at position `index`, mutable value.
    public func getIndexMut<a>(&a mut self, index: uint) -> Option<(&a K, &a mut V)> {
        self.entries.getMut(index).map(func(b) { (&b.key, &mut b.value) })
    }

    public func first<a>(&a self) -> Option<(&a K, &a V)> { self.getIndex(0) }

    public func last<a>(&a self) -> Option<(&a K, &a V)> {
        if self.entries.isEmpty() { None } else { self.getIndex(self.entries.len() - 1) }
    }

    public func iter<a>(&a self) -> Iter<a, K, V> {
        Iter { inner: self.entries.asSlice().iter() }
    }

    public func iterMut<a>(&a mut self) -> IterMut<a, K, V> {
        IterMut { inner: self.entries.asMutSlice().iterMut() }
    }

    public func keys<a>(&a self) -> Keys<a, K, V> {
        Keys { inner: self.entries.asSlice().iter() }
    }

    public func values<a>(&a self) -> Values<a, K, V> {
        Values { inner: self.entries.asSlice().iter() }
    }

    public func valuesMut<a>(&a mut self) -> ValuesMut<a, K, V> {
        ValuesMut { inner: self.entries.asMutSlice().iterMut() }
    }

    /// Rebuilds the hash index table from `self.entries`.
    func rebuild(&mut self, tableSize: uint) {
        var size = if tableSize < 8 { 8 as uint } else { tableSize }
        while size < self.entries.len() * 2 {
            size *= 2
        }
        var indices: Vec<uint> = Vec.withCapacity(size)
        var i: uint = 0
        while i < size {
            indices.push(EMPTY)
            i += 1
        }
        let mask = size - 1
        for (idx, b) in self.entries.iter().enumerate() {
            var pos = (b.hash as uint) & mask
            while indices[pos] != EMPTY {
                pos = (pos + 1) & mask
            }
            indices[pos] = idx + 2
        }
        self.indices = indices
        self.used = self.entries.len()
    }

    func ensureCapacity(&mut self) {
        if self.indices.isEmpty() {
            self.rebuild(8)
        } else if (self.used + 1) * 4 >= self.indices.len() * 3 {
            let nextSize = if self.entries.len() * 2 >= self.indices.len() {
                self.indices.len() * 2
            } else {
                self.indices.len()
            }
            self.rebuild(nextSize)
        }
    }

    /// Keeps only the entries that `f` says to, preserving order.
    public func retain<F: for<a> FnMut(&a K, &a mut V) -> bool>(&mut self, var f: F) {
        var kept: Vec<Bucket<K, V>> = Vec.withCapacity(self.entries.len())
        let old = replace(&mut self.entries, Vec.new())
        for var b in old.intoIter() {
            if f(&b.key, &mut b.value) {
                kept.push(b)
            }
        }
        self.entries = kept
        if !self.indices.isEmpty() {
            let sz = self.indices.len()
            self.rebuild(sz)
        }
    }

    /// Sorts the entries by a comparator on keys and values.
    public func sortBy<F: for<a> FnMut(&a K, &a V, &a K, &a V) -> Ordering>(&mut self, var cmp: F) {
        // Insertion sort / merge sort for stable order; entries count in JSON maps is small-to-medium.
        let n = self.entries.len()
        if n > 1 {
            var i: uint = 1
            while i < n {
                var j = i
                while j > 0 {
                    let ord = cmp(&self.entries[j - 1].key, &self.entries[j - 1].value, &self.entries[j].key, &self.entries[j].value)
                    if ord == Ordering.Greater {
                        self.entries.asMutSlice().swap(j - 1, j)
                        j -= 1
                    } else {
                        break
                    }
                }
                i += 1
            }
            if !self.indices.isEmpty() {
                let sz = self.indices.len()
                self.rebuild(sz)
            }
        }
    }
}

implement<K: Ord, V> IndexMap<K, V> {
    /// Sorts the entries in key order.
    public func sortKeys(&mut self) {
        self.sortBy(func(k1, _, k2, _) { k1.cmp(k2) })
    }
}

implement<K: Eq + Hash, V> IndexMap<K, V> {
    func findSlot<Q: ?Sized + Eq + Hash>(&self, key: &Q, hash: uint64) -> Option<(uint, uint)> where K: Borrow<Q> {
        if self.indices.isEmpty() {
            return None
        }
        let mask = self.indices.len() - 1
        var pos = (hash as uint) & mask
        loop {
            let slot = self.indices[pos]
            if slot == EMPTY {
                return None
            }
            if slot != TOMBSTONE {
                let idx = slot - 2
                let b = &self.entries[idx]
                if b.hash == hash && b.key.borrow() == key {
                    return Some((pos, idx))
                }
            }
            pos = (pos + 1) & mask
        }
    }

    public func getFull<a, Q: ?Sized + Eq + Hash>(&a self, key: &Q) -> Option<(uint, &a K, &a V)> where K: Borrow<Q> {
        let h = hashKey(key)
        match self.findSlot(key, h) {
            Some((_, idx)) => {
                let b = &self.entries[idx]
                Some((idx, &b.key, &b.value))
            }
            None => None
        }
    }

    public func get<a, Q: ?Sized + Eq + Hash>(&a self, key: &Q) -> Option<&a V> where K: Borrow<Q> {
        let h = hashKey(key)
        match self.findSlot(key, h) {
            Some((_, idx)) => Some(&self.entries[idx].value)
            None => None
        }
    }

    public func getMut<a, Q: ?Sized + Eq + Hash>(&a mut self, key: &Q) -> Option<&a mut V> where K: Borrow<Q> {
        let h = hashKey(key)
        match self.findSlot(key, h) {
            Some((_, idx)) => Some(&mut self.entries[idx].value)
            None => None
        }
    }

    public func getKeyValue<a, Q: ?Sized + Eq + Hash>(&a self, key: &Q) -> Option<(&a K, &a V)> where K: Borrow<Q> {
        let h = hashKey(key)
        match self.findSlot(key, h) {
            Some((_, idx)) => {
                let b = &self.entries[idx]
                Some((&b.key, &b.value))
            }
            None => None
        }
    }

    public func containsKey<Q: ?Sized + Eq + Hash>(&self, key: &Q) -> bool where K: Borrow<Q> {
        self.findSlot(key, hashKey(key)).isSome()
    }

    /// Inserts `(key, value)`. If `key` already existed, replaces its value in
    /// place (keeping its position) and returns the old value.
    public func insert(&mut self, key: K, value: V) -> Option<V> {
        let h = hashKey(&key)
        if let Some((_, idx)) = self.findSlot(&key, h) {
            return Some(replace(&mut self.entries[idx].value, value))
        }
        self.ensureCapacity()
        let idx = self.entries.len()
        self.entries.push(Bucket { hash: h, key, value })
        let mask = self.indices.len() - 1
        var pos = (h as uint) & mask
        while self.indices[pos] != EMPTY && self.indices[pos] != TOMBSTONE {
            pos = (pos + 1) & mask
        }
        if self.indices[pos] == EMPTY {
            self.used += 1
        }
        self.indices[pos] = idx + 2
        None
    }

    /// Removes `key` by swapping the last entry into its place (`O(1)`).
    public func swapRemoveEntry<Q: ?Sized + Eq + Hash>(&mut self, key: &Q) -> Option<(K, V)> where K: Borrow<Q> {
        let h = hashKey(key)
        let Some((pos, idx)) = self.findSlot(key, h) else { return None }
        self.indices[pos] = TOMBSTONE
        let lastIdx = self.entries.len() - 1
        let removed = self.entries.swapRemove(idx)
        if idx != lastIdx {
            // Update the moved entry's slot in `indices`.
            let movedHash = self.entries[idx].hash
            let mask = self.indices.len() - 1
            var p = (movedHash as uint) & mask
            loop {
                if self.indices[p] == lastIdx + 2 {
                    self.indices[p] = idx + 2
                    break
                }
                p = (p + 1) & mask
            }
        }
        Some((removed.key, removed.value))
    }

    public func swapRemove<Q: ?Sized + Eq + Hash>(&mut self, key: &Q) -> Option<V> where K: Borrow<Q> {
        self.swapRemoveEntry(key).map(func(e) { e.1 })
    }

    /// Removes `key`, shifting later entries left to preserve insertion order.
    public func shiftRemoveEntry<Q: ?Sized + Eq + Hash>(&mut self, key: &Q) -> Option<(K, V)> where K: Borrow<Q> {
        let h = hashKey(key)
        let Some((_, idx)) = self.findSlot(key, h) else { return None }
        let removed = self.entries.remove(idx)
        let sz = self.indices.len()
        self.rebuild(sz)
        Some((removed.key, removed.value))
    }

    public func shiftRemove<Q: ?Sized + Eq + Hash>(&mut self, key: &Q) -> Option<V> where K: Borrow<Q> {
        self.shiftRemoveEntry(key).map(func(e) { e.1 })
    }

    /// Removes the last entry.
    public func pop(&mut self) -> Option<(K, V)> {
        let lastIdx = match self.entries.len() {
            0 => return None
            n => n - 1
        }
        let b = self.entries.pop().unwrap()
        let mask = self.indices.len() - 1
        var p = (b.hash as uint) & mask
        loop {
            if self.indices[p] == lastIdx + 2 {
                self.indices[p] = TOMBSTONE
                break
            }
            p = (p + 1) & mask
        }
        Some((b.key, b.value))
    }

    /// Moves every entry from `other` into `self`.
    public func append(&mut self, other: &mut IndexMap<K, V>) {
        let moved = replace(&mut other.entries, Vec.new())
        other.clear()
        for b in moved.intoIter() {
            self.insert(b.key, b.value)
        }
    }

    /// Returns the `Entry` for `key`.
    public func entry<a>(&a mut self, key: K) -> Entry<a, K, V> {
        let h = hashKey(&key)
        match self.findSlot(&key, h) {
            Some((_, idx)) => Entry.Occupied(OccupiedEntry { map: self, index: idx })
            None => Entry.Vacant(VacantEntry { map: self, hash: h, key })
        }
    }
}

// --- Entry API ---

public enum Entry<a, K, V> {
    Occupied(OccupiedEntry<a, K, V>)
    Vacant(VacantEntry<a, K, V>)
}

public struct OccupiedEntry<a, K, V> {
    map: &a mut IndexMap<K, V>
    index: uint
}

public struct VacantEntry<a, K, V> {
    map: &a mut IndexMap<K, V>
    hash: uint64
    key: K
}

implement<a, K, V> OccupiedEntry<a, K, V> {
    public func index(&self) -> uint { self.index }
    public func key(&self) -> &K { &self.map.entries[self.index].key }
    public func get(&self) -> &V { &self.map.entries[self.index].value }
    public func getMut(&mut self) -> &mut V { &mut self.map.entries[self.index].value }
    public func intoMut(self) -> &a mut V { &mut self.map.entries[self.index].value }
    public func insert(&mut self, value: V) -> V { replace(&mut self.map.entries[self.index].value, value) }
}

implement<a, K: Eq + Hash, V> OccupiedEntry<a, K, V> {
    public func swapRemoveEntry(self) -> (K, V) {
        let idx = self.index
        let lastIdx = self.map.entries.len() - 1
        let hash = self.map.entries[idx].hash
        let mask = self.map.indices.len() - 1
        var p = (hash as uint) & mask
        loop {
            if self.map.indices[p] == idx + 2 {
                self.map.indices[p] = TOMBSTONE
                break
            }
            p = (p + 1) & mask
        }
        let removed = self.map.entries.swapRemove(idx)
        if idx != lastIdx {
            let movedHash = self.map.entries[idx].hash
            var q = (movedHash as uint) & mask
            loop {
                if self.map.indices[q] == lastIdx + 2 {
                    self.map.indices[q] = idx + 2
                    break
                }
                q = (q + 1) & mask
            }
        }
        (removed.key, removed.value)
    }

    public func swapRemove(self) -> V { self.swapRemoveEntry().1 }

    public func shiftRemoveEntry(self) -> (K, V) {
        let removed = self.map.entries.remove(self.index)
        let sz = self.map.indices.len()
        self.map.rebuild(sz)
        (removed.key, removed.value)
    }

    public func shiftRemove(self) -> V { self.shiftRemoveEntry().1 }
    public func remove(self) -> V { self.shiftRemove() }
    public func removeEntry(self) -> (K, V) { self.shiftRemoveEntry() }
}

implement<a, K, V> VacantEntry<a, K, V> {
    public func key(&self) -> &K { &self.key }
    public func intoKey(self) -> K { self.key }

    public func insert(self, value: V) -> &a mut V {
        self.map.ensureCapacity()
        let idx = self.map.entries.len()
        let h = self.hash
        self.map.entries.push(Bucket { hash: h, key: self.key, value })
        let mask = self.map.indices.len() - 1
        var pos = (h as uint) & mask
        while self.map.indices[pos] != EMPTY && self.map.indices[pos] != TOMBSTONE {
            pos = (pos + 1) & mask
        }
        if self.map.indices[pos] == EMPTY {
            self.map.used += 1
        }
        self.map.indices[pos] = idx + 2
        &mut self.map.entries[idx].value
    }
}

implement<a, K, V> Entry<a, K, V> {
    public func orInsert(self, default: V) -> &a mut V {
        match self {
            Entry.Occupied(e) => e.intoMut()
            Entry.Vacant(e) => e.insert(default)
        }
    }

    public func orInsertWith<F: FnOnce() -> V>(self, default: F) -> &a mut V {
        match self {
            Entry.Occupied(e) => e.intoMut()
            Entry.Vacant(e) => e.insert(default())
        }
    }

    public func key(&self) -> &K {
        match self {
            Entry.Occupied(e) => e.key()
            Entry.Vacant(e) => e.key()
        }
    }
}

// --- Iterators ---

public struct Iter<a, K, V> {
    inner: SliceIter<a, Bucket<K, V>>
}

implement<a, K, V> Iterator for Iter<a, K, V> {
    type Item = (&a K, &a V)
    func next(&mut self) -> Option<(&a K, &a V)> {
        self.inner.next().map(func(b) { (&b.key, &b.value) })
    }
    func sizeHint(&self) -> (uint, Option<uint>) { self.inner.sizeHint() }
}

public struct IterMut<a, K, V> {
    inner: SliceIterMut<a, Bucket<K, V>>
}

implement<a, K, V> Iterator for IterMut<a, K, V> {
    type Item = (&a K, &a mut V)
    func next(&mut self) -> Option<(&a K, &a mut V)> {
        self.inner.next().map(func(b) { (&b.key, &mut b.value) })
    }
    func sizeHint(&self) -> (uint, Option<uint>) { self.inner.sizeHint() }
}

public struct IntoIter<K, V> {
    entries: Vec<Bucket<K, V>>
    pos: uint
}

implement<K, V> Iterator for IntoIter<K, V> {
    type Item = (K, V)
    func next(&mut self) -> Option<(K, V)> {
        if self.pos >= self.entries.len() {
            return None
        }
        // Drain from the front in order.
        let b = self.entries.remove(0)
        Some((b.key, b.value))
    }
    func sizeHint(&self) -> (uint, Option<uint>) {
        let rem = self.entries.len()
        (rem, Some(rem))
    }
}

public struct Keys<a, K, V> {
    inner: SliceIter<a, Bucket<K, V>>
}

implement<a, K, V> Iterator for Keys<a, K, V> {
    type Item = &a K
    func next(&mut self) -> Option<&a K> { self.inner.next().map(func(b) { &b.key }) }
    func sizeHint(&self) -> (uint, Option<uint>) { self.inner.sizeHint() }
}

public struct Values<a, K, V> {
    inner: SliceIter<a, Bucket<K, V>>
}

implement<a, K, V> Iterator for Values<a, K, V> {
    type Item = &a V
    func next(&mut self) -> Option<&a V> { self.inner.next().map(func(b) { &b.value }) }
    func sizeHint(&self) -> (uint, Option<uint>) { self.inner.sizeHint() }
}

public struct ValuesMut<a, K, V> {
    inner: SliceIterMut<a, Bucket<K, V>>
}

implement<a, K, V> Iterator for ValuesMut<a, K, V> {
    type Item = &a mut V
    func next(&mut self) -> Option<&a mut V> { self.inner.next().map(func(b) { &mut b.value }) }
    func sizeHint(&self) -> (uint, Option<uint>) { self.inner.sizeHint() }
}

// --- Standard traits ---

implement<K, V> Default for IndexMap<K, V> {
    func default() -> IndexMap<K, V> { IndexMap.new() }
}

implement<K: Clone, V: Clone> Clone for IndexMap<K, V> {
    func clone(&self) -> IndexMap<K, V> {
        IndexMap {
            entries: self.entries.clone(),
            indices: self.indices.clone(),
            used: self.used
        }
    }
}

/// Equality ignores insertion order, matching Rust's `IndexMap::eq`.
implement<K: Eq + Hash, V: PartialEq> PartialEq for IndexMap<K, V> {
    func eq(&self, other: &IndexMap<K, V>) -> bool {
        if self.len() != other.len() {
            return false
        }
        for (k, v) in self.iter() {
            match other.get(k) {
                Some(ov) if *v == *ov => {}
                _ => return false
            }
        }
        true
    }
}

implement<K: Eq + Hash, V: Eq> Eq for IndexMap<K, V> {}

implement<K: Hash, V: Hash> Hash for IndexMap<K, V> {
    func hash<H: Hasher>(&self, state: &mut H) {
        self.len().hash(state)
        for (k, v) in self.iter() {
            k.hash(state)
            v.hash(state)
        }
    }
}

implement<K: fmt.Debug, V: fmt.Debug> fmt.Debug for IndexMap<K, V> {
    func fmt(&self, f: &mut fmt.Formatter) -> error<fmt.Error> {
        var m = f.debugMap()
        for (k, v) in self.iter() {
            m.entry(k, v)
        }
        m.finish()?
    }
}

implement<a, K: Eq + Hash + Borrow<Q>, Q: ?Sized + Eq + Hash, V> Index<&a Q> for IndexMap<K, V> {
    type Output = V
    func index(&self, key: &a Q) -> &V { self.get(key).expect("no entry found for key") }
}

implement<a, K: Eq + Hash + Borrow<Q>, Q: ?Sized + Eq + Hash, V> IndexMut<&a Q> for IndexMap<K, V> {
    func indexMut(&mut self, key: &a Q) -> &mut V { self.getMut(key).expect("no entry found for key") }
}

implement<K: Eq + Hash, V> FromIterator<(K, V)> for IndexMap<K, V> {
    func fromIter<I: IntoIterator<Item = (K, V)>>(iter: I) -> IndexMap<K, V> {
        var map = IndexMap.new()
        for (k, v) in iter.intoIter() {
            map.insert(k, v)
        }
        map
    }
}

implement<K: Eq + Hash, V> Extend<(K, V)> for IndexMap<K, V> {
    func extend<I: IntoIterator<Item = (K, V)>>(&mut self, iter: I) {
        for (k, v) in iter.intoIter() {
            self.insert(k, v)
        }
    }
}

implement<K, V> IntoIterator for IndexMap<K, V> {
    type Item = (K, V)
    type IntoIter = IntoIter<K, V>
    func intoIter(self) -> IntoIter<K, V> { IntoIter { entries: self.entries, pos: 0 } }
}

implement<a, K, V> IntoIterator for &a IndexMap<K, V> {
    type Item = (&a K, &a V)
    type IntoIter = Iter<a, K, V>
    func intoIter(self) -> Iter<a, K, V> { self.iter() }
}

implement<a, K, V> IntoIterator for &a mut IndexMap<K, V> {
    type Item = (&a K, &a mut V)
    type IntoIter = IterMut<a, K, V>
    func intoIter(self) -> IterMut<a, K, V> { self.iterMut() }
}

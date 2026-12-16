package indexmap_tests

import { Entry, IndexMap, IndexSet } from "indexmap"

@test
func preservesInsertionOrder() {
    var m: IndexMap<String, int32> = IndexMap.new()
    assertEq(m.insert("c".toString(), 3), None)
    assertEq(m.insert("a".toString(), 1), None)
    assertEq(m.insert("b".toString(), 2), None)
    // Replacing an existing key keeps its position.
    assertEq(m.insert("a".toString(), 10), Some(1))

    let ks: Vec<&string> = m.keys().map(func(k) { k.asStr() }).collect()
    assertEq(ks, vec["c", "a", "b"])
    assertEq(m["a"], 10)
    assertEq(m.get("b"), Some(&2))
    assertEq(m.get("z"), None)

    // Equality ignores order.
    var m2: IndexMap<String, int32> = IndexMap.new()
    m2.insert("b".toString(), 2)
    m2.insert("c".toString(), 3)
    m2.insert("a".toString(), 10)
    assertEq(m, m2)
}

@test
func removeEntryRetainAndSort() {
    var m: IndexMap<String, int32> = IndexMap.new()
    m.insert("x".toString(), 1)
    m.insert("y".toString(), 2)
    m.insert("z".toString(), 3)
    m.insert("w".toString(), 4)

    assertEq(m.shiftRemove("y"), Some(2))
    let ks1: Vec<&string> = m.keys().map(func(k) { k.asStr() }).collect()
    assertEq(ks1, vec["x", "z", "w"])

    assertEq(m.swapRemove("x"), Some(1))
    let ks2: Vec<&string> = m.keys().map(func(k) { k.asStr() }).collect()
    assertEq(ks2, vec["w", "z"])

    *m.entry("k".toString()).orInsert(99) += 1
    assertEq(m["k"], 100)

    m.sortKeys()
    let ks3: Vec<&string> = m.keys().map(func(k) { k.asStr() }).collect()
    assertEq(ks3, vec["k", "w", "z"])

    m.retain(func(_, v) { *v >= 4 })
    assertEq(m.len(), 2)
}

@test
func indexSetWorks() {
    var s: IndexSet<String> = IndexSet.new()
    assert(s.insert("second".toString()))
    assert(s.insert("first".toString()))
    assert(!s.insert("second".toString()))
    assert(s.contains("first"))
    let items: Vec<&string> = s.iter().map(func(x) { x.asStr() }).collect()
    assertEq(items, vec["second", "first"])
}

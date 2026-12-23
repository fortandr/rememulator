// Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
//! A plain tree of named values. A game describes each frame as one of these, so that nothing a game writes
//! depends on what the picture is drawn with.
#[derive(Debug, Clone, PartialEq)]
pub enum Value { Bool(bool), Int(i64), Str(&'static str), List(Vec<Value>), Map(Vec<(&'static str, Value)>) }
impl From<bool> for Value { fn from(v: bool) -> Self { Value::Bool(v) } }
impl From<i64> for Value { fn from(v: i64) -> Self { Value::Int(v) } }
impl From<i32> for Value { fn from(v: i32) -> Self { Value::Int(v.into()) } }
impl From<u8> for Value { fn from(v: u8) -> Self { Value::Int(v.into()) } }
impl From<usize> for Value { fn from(v: usize) -> Self { Value::Int(v as i64) } }
impl From<&'static str> for Value { fn from(v: &'static str) -> Self { Value::Str(v) } }

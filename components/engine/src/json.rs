//! The little JSON our helpers need: reading their own tables, writing answers.
//! Written here because nothing is taken from outside; it refuses what it does not know.
// Not every program uses all of it.
#![allow(dead_code)]

use std::fmt::Write as _;

#[derive(Debug, Clone, PartialEq)]
pub enum Value {
    Null,
    Bool(bool),
    Number(f64),
    Text(String),
    List(Vec<Value>),
    Map(Vec<(String, Value)>),
}

impl Value {
    pub fn get(&self, key: &str) -> &Value {
        match self {
            Self::Map(all) => all.iter().find(|one| one.0 == key).map_or(&Self::Null, |one| &one.1),
            _ => &Self::Null,
        }
    }

    pub fn at(&self, place: usize) -> &Value {
        self.list().get(place).unwrap_or(&Self::Null)
    }

    pub fn list(&self) -> &[Value] {
        if let Self::List(all) = self { all } else { &[] }
    }

    pub fn text(&self) -> &str {
        if let Self::Text(text) = self { text } else { "" }
    }
}

/// Text as it stands in JSON, with its quotes.
pub fn quoted(text: &str) -> String {
    let mut out = String::from("\"");
    for sign in text.chars() {
        match sign {
            '"' | '\\' => {
                out.push('\\');
                out.push(sign);
            }
            sign if u32::from(sign) < 0x20 => {
                let _ = write!(out, "\\u{:04x}", u32::from(sign));
            }
            sign => out.push(sign),
        }
    }
    out.push('"');
    out
}

/// Nothing when it is not JSON.
pub fn read(text: &str) -> Option<Value> {
    let mut reader = Reader { rest: text };
    let value = reader.value(0)?;
    reader.rest.trim_start().is_empty().then_some(value)
}

struct Reader<'a> {
    rest: &'a str,
}

impl Reader<'_> {
    fn eat(&mut self, what: &str) -> Option<()> {
        self.rest = self.rest.trim_start().strip_prefix(what)?;
        Some(())
    }

    fn value(&mut self, depth: u8) -> Option<Value> {
        // Boxes in boxes without end would use up the memory of the program.
        if depth > 60 {
            return None;
        }
        self.rest = self.rest.trim_start();
        match self.rest.chars().next()? {
            '"' => self.string().map(Value::Text),
            '[' => {
                self.eat("[")?;
                let mut all = Vec::new();
                if self.eat("]").is_some() {
                    return Some(Value::List(all));
                }
                loop {
                    all.push(self.value(depth + 1)?);
                    if self.eat("]").is_some() {
                        return Some(Value::List(all));
                    }
                    self.eat(",")?;
                }
            }
            '{' => {
                self.eat("{")?;
                let mut all = Vec::new();
                if self.eat("}").is_some() {
                    return Some(Value::Map(all));
                }
                loop {
                    self.rest = self.rest.trim_start();
                    let key = self.string()?;
                    self.eat(":")?;
                    all.push((key, self.value(depth + 1)?));
                    if self.eat("}").is_some() {
                        return Some(Value::Map(all));
                    }
                    self.eat(",")?;
                }
            }
            _ => {
                for (word, value) in [("null", Value::Null), ("true", Value::Bool(true)), ("false", Value::Bool(false))] {
                    if self.eat(word).is_some() {
                        return Some(value);
                    }
                }
                let end = self.rest.find(|sign: char| !sign.is_ascii_digit() && !"+-.eE".contains(sign)).unwrap_or(self.rest.len());
                let number = self.rest.get(..end)?.parse().ok()?;
                self.rest = self.rest.get(end..)?;
                Some(Value::Number(number))
            }
        }
    }

    fn string(&mut self) -> Option<String> {
        let mut out = String::new();
        let mut signs = self.rest.strip_prefix('"')?.chars();
        loop {
            match signs.next()? {
                '"' => {
                    self.rest = signs.as_str();
                    return Some(out);
                }
                '\\' => match signs.next()? {
                    'n' => out.push('\n'),
                    't' => out.push('\t'),
                    'r' => out.push('\r'),
                    'b' => out.push('\u{8}'),
                    'f' => out.push('\u{c}'),
                    'u' => {
                        let mut half = four(&mut signs)?;
                        if (0xD800..0xDC00).contains(&half) {
                            // A sign outside the first 65536 comes in two halves.
                            if (signs.next()?, signs.next()?) != ('\\', 'u') {
                                return None;
                            }
                            half = 0x10000 + ((half - 0xD800) << 10) + four(&mut signs)?.checked_sub(0xDC00)?;
                        }
                        out.push(char::from_u32(half)?);
                    }
                    sign @ ('"' | '\\' | '/') => out.push(sign),
                    _ => return None,
                },
                sign => out.push(sign),
            }
        }
    }
}

fn four(signs: &mut std::str::Chars) -> Option<u32> {
    (0..4).try_fold(0, |sum, _| Some(sum * 16 + signs.next()?.to_digit(16)?))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_what_it_writes() {
        for text in ["", "a\"b\\c\nd é", "😀 / tab\t"] {
            assert_eq!(read(&quoted(text)), Some(Value::Text(text.into())));
        }
        assert_eq!(read(r#""\ud83d\ude00\/""#), Some(Value::Text("😀/".into())));
        let all = read(r#" {"a": [1, -2.5e1, true, null, []], "b": {"c": "d"}} "#).unwrap();
        assert_eq!((all.get("a").at(1), all.get("b").get("c").text(), all.get("x").at(3)), (&Value::Number(-25.0), "d", &Value::Null));
    }

    #[test]
    fn refuses_what_is_not_json() {
        for text in ["", "{", "[1,]", "[1 2]", "{\"a\"}", "\"a", "\"\\ud83d\"", "\"\\ud83d\\u0041\"", "nul", "1 2", "--1", &"[".repeat(5000)] {
            assert_eq!(read(text), None, "{text:.20}");
        }
    }
}

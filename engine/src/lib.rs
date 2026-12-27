//! Thin C wrapper around harper-core. One engine, used from one Swift queue.
use harper_core::linting::{LintGroup, Suggestion};
use harper_core::parsers::PlainEnglish;
use harper_core::spell::{FstDictionary, MergedDictionary, MutableDictionary};
use harper_core::{Dialect, DictWordMetadata, Document};
use serde_json::json;
use std::ffi::{c_char, CStr, CString};
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::sync::Arc;

pub struct Engine {
    dict: Arc<MergedDictionary>,
    group: LintGroup,
}

fn build(words: &str) -> Engine {
    let mut user = MutableDictionary::new();
    for w in words.lines().map(str::trim).filter(|w| !w.is_empty()) {
        user.append_word_str(w, DictWordMetadata::default());
    }
    let mut merged = MergedDictionary::new();
    merged.add_dictionary(FstDictionary::curated());
    merged.add_dictionary(Arc::new(user));
    let dict = Arc::new(merged);
    let group = LintGroup::new_curated(dict.clone(), Dialect::American);
    Engine { dict, group }
}

pub fn lint_json(e: &mut Engine, text: &str) -> String {
    let chars: Vec<char> = text.chars().collect();
    // char index -> UTF-16 offset, which is what NSString and the AX API use
    let mut u16at = Vec::with_capacity(chars.len() + 1);
    let mut n = 0usize;
    for c in &chars {
        u16at.push(n);
        n += c.len_utf16();
    }
    u16at.push(n);

    let doc = Document::new_from_chars(chars.clone().into(), &PlainEnglish, &e.dict);
    let mut all: Vec<(String, harper_core::linting::Lint)> = e
        .group
        .organized_lints(&doc)
        .into_iter()
        .flat_map(|(rule, ls)| ls.into_iter().map(move |l| (rule.clone(), l)))
        .collect();
    // when two rules hit the same text, keep the more important one
    all.sort_by_key(|(_, l)| (l.priority, l.span.start));
    let mut kept: Vec<(String, harper_core::linting::Lint)> = Vec::new();
    for (r, l) in all {
        if l.span.end > chars.len() || l.span.start > l.span.end {
            continue;
        }
        if !kept.iter().any(|(_, k)| l.span.start < k.span.end && k.span.start < l.span.end) {
            kept.push((r, l));
        }
    }
    kept.sort_by_key(|(_, l)| l.span.start);

    let out: Vec<_> = kept
        .iter()
        .map(|(rule, l)| {
            let wrong = l.get_str(&chars);
            let fixes: Vec<String> = l
                .suggestions
                .iter()
                .take(4)
                .map(|s| match s {
                    Suggestion::ReplaceWith(c) => c.iter().collect(),
                    Suggestion::InsertAfter(c) => format!("{}{}", wrong, c.iter().collect::<String>()),
                    Suggestion::Remove => String::new(),
                })
                .collect();
            json!({"start": u16at[l.span.start], "end": u16at[l.span.end], "rule": rule,
                   "kind": l.lint_kind.to_string_key(), "message": l.message,
                   "wrong": wrong, "fixes": fixes})
        })
        .collect();
    serde_json::to_string(&out).unwrap_or_else(|_| "[]".into())
}

pub fn new_engine(words: &str) -> Engine {
    build(words)
}

unsafe fn s<'a>(p: *const c_char) -> &'a str {
    if p.is_null() { "" } else { CStr::from_ptr(p).to_str().unwrap_or("") }
}

/// `words` is the personal dictionary, one word per line.
#[no_mangle]
pub unsafe extern "C" fn slip_new(words: *const c_char) -> *mut Engine {
    Box::into_raw(Box::new(build(s(words))))
}

#[no_mangle]
pub unsafe extern "C" fn slip_free(e: *mut Engine) {
    if !e.is_null() {
        drop(Box::from_raw(e));
    }
}

/// Returns a JSON array. Free it with slip_free_str.
#[no_mangle]
pub unsafe extern "C" fn slip_lint(e: *mut Engine, text: *const c_char) -> *mut c_char {
    let text = s(text);
    let json = catch_unwind(AssertUnwindSafe(|| lint_json(&mut *e, text))).unwrap_or_else(|_| "[]".into());
    CString::new(json).unwrap_or_default().into_raw()
}

#[no_mangle]
pub unsafe extern "C" fn slip_free_str(p: *mut c_char) {
    if !p.is_null() {
        drop(CString::from_raw(p));
    }
}

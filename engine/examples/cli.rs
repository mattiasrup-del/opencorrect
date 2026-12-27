use std::io::Read;
fn main() {
    let mut t = String::new();
    std::io::stdin().read_to_string(&mut t).unwrap();
    let a = std::time::Instant::now();
    let mut e = slipcore::new_engine("");
    eprintln!("load {:?}", a.elapsed());
    for line in t.lines() {
        let a = std::time::Instant::now();
        let j = slipcore::lint_json(&mut e, line);
        let v: Vec<serde_json::Value> = serde_json::from_str(&j).unwrap();
        println!("{:>7.1?} {}", a.elapsed(), line);
        for l in v { println!("          -> [{} / {}] {} => {}", l["kind"], l["rule"], l["wrong"], l["fixes"]); }
    }
}

//! How the drives of this PC are, in numbers that udisks knows without a password.
//!
//!   shell-drives     JSON: name, state ("good", "bad" or "unknown"), degrees, hours, size
mod json;
mod settings;

use json::{Value, quoted};
use settings::run;
use std::process::ExitCode;

fn number(value: &Value) -> Option<f64> {
    if let Value::Number(one) = value { Some(*one) } else { None }
}

fn is(value: &Value, what: bool) -> bool {
    *value == Value::Bool(what)
}

/// What udisks says, as busctl writes it. Sticks and discs are not drives of the PC.
fn answer(all: &Value) -> String {
    let Value::Map(objects) = all.get("data").at(0) else { return "[]".to_owned() };
    let mut found: Vec<String> = Vec::new();
    for (path, faces) in objects {
        let drive = faces.get("org.freedesktop.UDisks2.Drive");
        let about = |name: &str| drive.get(name).get("data");
        if !path.contains("/drives/") || is(about("MediaRemovable"), true) || is(about("Removable"), true) {
            continue;
        }
        let nvme = faces.get("org.freedesktop.UDisks2.NVMe.Controller");
        let ata = faces.get("org.freedesktop.UDisks2.Drive.Ata");
        let (state, kelvin, hours) = if *nvme != Value::Null {
            let read = number(nvme.get("SmartUpdated").get("data")).is_some_and(|when| when > 0.0);
            let state = if !read { "unknown" } else if nvme.get("SmartCriticalWarning").get("data").list().is_empty() { "good" } else { "bad" };
            (state, number(nvme.get("SmartTemperature").get("data")), number(nvme.get("SmartPowerOnHours").get("data")))
        } else if is(ata.get("SmartEnabled").get("data"), true) && number(ata.get("SmartUpdated").get("data")).is_some_and(|when| when > 0.0) {
            let broken = number(ata.get("SmartNumBadSectors").get("data")).is_some_and(|many| many > 0.0);
            let state = if is(ata.get("SmartFailing").get("data"), true) || broken { "bad" } else { "good" };
            (state, number(ata.get("SmartTemperature").get("data")), number(ata.get("SmartPowerOnSeconds").get("data")).map(|one| one / 3600.0))
        } else {
            ("unknown", None, None)
        };
        // Zero stands for "not known" with all of these.
        let whole = |one: Option<f64>, less: f64| one.filter(|one| *one > 0.0).map_or("null".to_owned(), |one| format!("{:.0}", one - less));
        found.push(format!(
            "{{\"name\":{},\"state\":\"{state}\",\"degrees\":{},\"hours\":{},\"size\":{}}}",
            quoted(about("Model").text()), whole(kelvin, 273.15), whole(hours, 0.0), whole(number(about("Size")).map(|one| one / 1e9), 0.0)
        ));
    }
    format!("[{}]", found.join(","))
}

fn main() -> ExitCode {
    let (good, text) = run(&["busctl", "--json=short", "call", "org.freedesktop.UDisks2", "/org/freedesktop/UDisks2", "org.freedesktop.DBus.ObjectManager", "GetManagedObjects"]);
    let Some(all) = good.then(|| json::read(&text)).flatten() else { return ExitCode::FAILURE };
    println!("{}", answer(&all));
    ExitCode::SUCCESS
}

#[cfg(test)]
mod tests {
    use super::{answer, json};

    fn said(drive: &str, more: &str) -> String {
        answer(&json::read(&format!(r#"{{"type":"a","data":[{{"/org/freedesktop/UDisks2/drives/X":{{"org.freedesktop.UDisks2.Drive":{{"Model":{{"data":"Disk"}}{drive}}}{more}}}}}]}}"#)).unwrap())
    }

    #[test]
    fn says_how_a_drive_is() {
        let nvme = |warning: &str| format!(r#","org.freedesktop.UDisks2.NVMe.Controller":{{"SmartUpdated":{{"data":5}},"SmartCriticalWarning":{{"data":[{warning}]}},"SmartPowerOnHours":{{"data":8602}},"SmartTemperature":{{"data":320}}}}"#);
        assert_eq!(said(r#","Size":{"data":2000000000000}"#, &nvme("")), r#"[{"name":"Disk","state":"good","degrees":47,"hours":8602,"size":2000}]"#);
        assert!(said("", &nvme(r#""spare""#)).contains(r#""state":"bad""#));
        let ata = |bad: u32, when: u32| format!(r#","org.freedesktop.UDisks2.Drive.Ata":{{"SmartEnabled":{{"data":true}},"SmartUpdated":{{"data":{when}}},"SmartFailing":{{"data":false}},"SmartNumBadSectors":{{"data":{bad}}},"SmartPowerOnSeconds":{{"data":7200}}}}"#);
        assert_eq!(said("", &ata(0, 9)), r#"[{"name":"Disk","state":"good","degrees":null,"hours":2,"size":null}]"#);
        assert!(said("", &ata(3, 9)).contains(r#""state":"bad""#));
        // Never "good" without having looked.
        assert!(said("", &ata(0, 0)).contains(r#""state":"unknown""#));
        assert!(said("", "").contains(r#""state":"unknown""#));
        assert_eq!(said(r#","Removable":{"data":true}"#, ""), "[]");
    }
}
